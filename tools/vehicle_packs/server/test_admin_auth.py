"""Unit tests of the admin panel login (T-051): `python3 -m unittest test_admin_auth`."""
import unittest

from admin_auth import AdminAuth, LockedOut, cookie_token, set_cookie


class AuthTest(unittest.TestCase):
    def setUp(self):
        self.now = 1000.0
        self.auth = AdminAuth("secret", clock=lambda: self.now)

    def test_login_gives_a_session_until_logout_or_expiry(self):
        self.assertIsNone(self.auth.login("wrong", "1.2.3.4"))
        token = self.auth.login("secret", "1.2.3.4")
        self.assertTrue(self.auth.valid(token))
        self.assertFalse(self.auth.valid("forged"))
        self.auth.logout(token)
        self.assertFalse(self.auth.valid(token))
        token = self.auth.login("secret", "1.2.3.4")
        self.now += 8 * 24 * 3600
        self.assertFalse(self.auth.valid(token))

    def test_five_failures_lock_the_address_for_the_window(self):
        for _ in range(5):
            self.assertIsNone(self.auth.login("x", "9.9.9.9"))
        with self.assertRaises(LockedOut):
            self.auth.login("secret", "9.9.9.9")
        self.assertIsNotNone(self.auth.login("secret", "1.1.1.1"), "other addresses unaffected")
        self.now += 16 * 60
        self.assertIsNotNone(self.auth.login("secret", "9.9.9.9"))

    def test_cookie_round_trip(self):
        header = set_cookie("abc")
        self.assertIn("HttpOnly", header)
        self.assertIn("SameSite=Strict", header)
        self.assertIn("Path=/admin", header)
        self.assertEqual(cookie_token("other=1; carwars_admin=abc; x=2"), "abc")
        self.assertEqual(cookie_token(""), "")


if __name__ == "__main__":
    unittest.main()
