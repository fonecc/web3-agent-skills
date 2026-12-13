"""Execute the compiled escrow and legacy SPL Token program in a fresh local VM."""

import json
from hashlib import sha256
from pathlib import Path
from struct import pack, unpack_from
import unittest

from solders.account import Account
from solders.instruction import AccountMeta, Instruction
from solders.keypair import Keypair
from solders.litesvm import LiteSVM
from solders.pubkey import Pubkey
from solders.system_program import ID as SYSTEM
from solders.token import ID as TOKEN
from solders.transaction import Transaction
from solders.transaction_metadata import FailedTransactionMetadata, TransactionMetadata
from solders.transaction_status import InstructionErrorCustom, TransactionErrorInstructionError

PROGRAM = Pubkey.from_string("7TBa2DF2YyCo7Kgx4EGbPxQj8nU3hfP3mStJFDxh7RXG")
BINARY = Path(__file__).resolve().parents[1] / "target/deploy/escrow_demo.so"


def discriminator(kind, name):
    return sha256(f"{kind}:{name}".encode()).digest()[:8]


class Settlement(unittest.TestCase):
    def setUp(self):
        self.vm = LiteSVM()
        self.vm.add_program_from_file(PROGRAM, BINARY)
        self.payer, self.beneficiary, self.sponsor = (Keypair() for _ in range(3))
        for signer in (self.payer, self.beneficiary, self.sponsor):
            self.assertIsInstance(self.vm.airdrop(signer.pubkey(), 100_000_000), TransactionMetadata)

    @classmethod
    def setUpClass(cls):
        cls.idl = json.loads((BINARY.parents[1] / "idl/escrow_demo.json").read_text())

    def submit(self, name, values, expected_args, roles, signer, expected_error=None):
        spec = next(ix for ix in self.idl["instructions"] if ix["name"] == name)
        self.assertEqual([field["name"] for field in spec["accounts"]], list(roles))
        self.assertEqual([arg["name"] for arg in spec["args"]], list(values))
        metas = [AccountMeta(roles[field["name"]].pubkey, field.get("signer", False),
                             field.get("writable", False)) for field in spec["accounts"]]
        formats = {"bool": "<?", "u64": "<Q"}
        data = bytes(spec["discriminator"]) + b"".join(
            pack(formats[arg["type"]], values[arg["name"]]) for arg in spec["args"])
        ix = Instruction(Pubkey.from_string(self.idl["address"]), data, metas)
        # Compare before message compilation merges duplicate keys and their privileges.
        self.assertEqual(ix.program_id, PROGRAM)
        self.assertEqual(ix.accounts, list(roles.values()))
        self.assertEqual(ix.data, discriminator("global", name) + expected_args)
        tx = Transaction.new_signed_with_payer(
            [ix], self.sponsor.pubkey(), [self.sponsor, signer], self.vm.latest_blockhash()
        )
        result = self.vm.send_transaction(tx)
        if expected_error is None:
            self.assertIsInstance(result, TransactionMetadata, str(result))
        else:
            self.assertIsInstance(result, FailedTransactionMetadata, str(result))
            code = next(e["code"] for e in self.idl["errors"] if e["name"] == expected_error)
            self.assertEqual(result.err(), TransactionErrorInstructionError(0, InstructionErrorCustom(code)))

    def token_fixture(self, data):
        key = Pubkey.new_unique()
        rent = self.vm.minimum_balance_for_rent_exemption(len(data))
        self.vm.set_account(key, Account(rent, bytes(data), TOKEN))
        return key

    def token_account(self, mint, authority, amount):
        # Legacy SPL Token layout: mint, authority, amount and initialized state.
        data = bytearray(165)
        data[:72] = bytes(mint) + bytes(authority) + pack("<Q", amount)
        data[108] = 1
        return self.token_fixture(data)

    def balance(self, key):
        return unpack_from("<Q", self.vm.get_account(key).data, 64)[0]

    def check_settlement(self, release):
        payer, beneficiary = self.payer.pubkey(), self.beneficiary.pubkey()
        # Initialized legacy mint, 10 base units, zero decimals and no authorities.
        mint_data = bytearray(82)
        mint_data[36:46] = pack("<QBB", 10, 0, 1)
        mint = self.token_fixture(mint_data)
        source = self.token_account(mint, payer, 10)
        destination = self.token_account(mint, beneficiary if release else payer, 0)
        escrow_id = pack("<Q", 42)
        seeds = [b"escrow:v1", bytes(payer), bytes(beneficiary), bytes(mint), escrow_id]
        escrow, _ = Pubkey.find_program_address(seeds, PROGRAM)
        vault, _ = Pubkey.find_program_address([b"escrow-vault:v1", bytes(escrow)], PROGRAM)
        self.submit("initialize", {"escrow_id": 42, "amount": 7}, escrow_id + pack("<Q", 7), {
            "payer": AccountMeta(payer, True, True),
            "beneficiary": AccountMeta(beneficiary, False, False),
            "mint": AccountMeta(mint, False, False),
            "escrow": AccountMeta(escrow, False, True),
            "vault": AccountMeta(vault, False, True),
            "source": AccountMeta(source, False, True),
            "token_program": AccountMeta(TOKEN, False, False),
            "system_program": AccountMeta(SYSTEM, False, False),
        }, self.payer)
        state = self.vm.get_account(escrow)
        expected = (discriminator("account", "EscrowState") + escrow_id + bytes(payer)
                    + bytes(beneficiary) + bytes(mint) + bytes(vault) + pack("<Q?", 7, False))
        self.assertEqual(state.owner, PROGRAM)
        self.assertEqual(state.data, expected)
        self.assertEqual((self.balance(source), self.balance(vault)), (3, 7))
        rent = self.vm.get_balance(vault)
        self.assertGreater(rent, 0)
        before = self.vm.get_balance(payer)
        actor = self.payer if release else self.beneficiary
        other = self.beneficiary if release else self.payer
        wrong_destination = self.token_account(mint, actor.pubkey(), 0)

        def settle(signer, recipient, error=None):
            self.submit("settle", {"release": release}, pack("<?", release), {
                "actor": AccountMeta(signer.pubkey(), True, False),
                "payer": AccountMeta(payer, False, True),
                "mint": AccountMeta(mint, False, False),
                "escrow": AccountMeta(escrow, False, True),
                "vault": AccountMeta(vault, False, True),
                "destination": AccountMeta(recipient, False, True),
                "token_program": AccountMeta(TOKEN, False, False),
            }, signer, error)

        # The sponsor pays transaction fees separately from the rent recipient.
        keys = [escrow, vault, destination, wrong_destination, payer]
        funded = [self.vm.get_account(key) for key in keys]
        for signer, recipient, error in [(other, destination, "WrongActor"),
                                         (actor, wrong_destination, "WrongDestination")]:
            with self.subTest(error=error):
                settle(signer, recipient, error)
                self.assertEqual([self.vm.get_account(key) for key in keys], funded)

        settle(actor, destination)
        self.assertEqual(self.balance(destination), 7)
        self.assertIsNone(self.vm.get_account(vault))
        self.assertEqual(self.vm.get_balance(payer), before + rent)
        self.assertEqual(self.vm.get_account(escrow).data, expected[:-1] + bytes([1]))

    def test_release_to_beneficiary(self):
        self.check_settlement(True)

    def test_refund_to_payer(self):
        self.check_settlement(False)


if __name__ == "__main__":
    unittest.main(verbosity=2)
