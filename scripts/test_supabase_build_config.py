import unittest

from validate_supabase_build_config import validate


class SupabaseBuildConfigTests(unittest.TestCase):
    def test_accepts_valid_project_url_and_publishable_key(self):
        self.assertTrue(validate(
            "https://abc-123.supabase.co",
            "sb_publishable_test-value",
        )[0])

    def test_accepts_default_https_port_and_root_path(self):
        self.assertTrue(validate(
            "https://abc.supabase.co:443/",
            "sb_publishable_test-value",
        )[0])

    def test_rejects_wrong_hostname_suffix(self):
        self.assertFalse(validate(
            "https://abc.supabase.co.attacker.example",
            "sb_publishable_test-value",
        )[0])

    def test_rejects_custom_port_and_credentials(self):
        self.assertFalse(validate(
            "https://abc.supabase.co:444",
            "sb_publishable_test-value",
        )[0])
        self.assertFalse(validate(
            "https://user:pass@abc.supabase.co",
            "sb_publishable_test-value",
        )[0])

    def test_rejects_url_path_query_and_fragment(self):
        for url in (
            "https://abc.supabase.co/rest/v1",
            "https://abc.supabase.co?x=1",
            "https://abc.supabase.co#fragment",
        ):
            with self.subTest(url=url):
                self.assertFalse(validate(url, "sb_publishable_test-value")[0])

    def test_rejects_malformed_port_and_surrounding_whitespace(self):
        self.assertFalse(validate(
            "https://abc.supabase.co:invalid",
            "sb_publishable_test-value",
        )[0])
        self.assertFalse(validate(
            " https://abc.supabase.co",
            "sb_publishable_test-value",
        )[0])

    def test_rejects_empty_or_invalid_publishable_key(self):
        for key in ("", "sb_publishable_", "sb_secret_test", "sb_publishable_bad key"):
            with self.subTest(key=key):
                self.assertFalse(validate("https://abc.supabase.co", key)[0])


if __name__ == "__main__":
    unittest.main()
