import json
import sys
import unittest
from datetime import datetime, timezone
from unittest.mock import MagicMock

# boto3 comes with the Lambda runtime; tests never talk to AWS.
sys.modules.setdefault("boto3", MagicMock())

import lambda_function  # noqa: E402


class FakeTable:
    def __init__(self, pages=None):
        self.pages = pages or [[]]
        self.saved = []

    def put_item(self, Item):
        self.saved.append(Item)

    def scan(self, **kwargs):
        page = kwargs.get("ExclusiveStartKey", {"page": 0})["page"]
        response = {"Items": self.pages[page]}
        if page + 1 < len(self.pages):
            response["LastEvaluatedKey"] = {"page": page + 1}
        return response


class HandlerTest(unittest.TestCase):
    def use(self, table):
        lambda_function.table = table
        return table

    def call(self, method, body=None):
        response = lambda_function.lambda_handler({"httpMethod": method, "body": body}, None)
        return response["statusCode"], json.loads(response["body"])

    def test_view_saves_only_known_fields(self):
        table = self.use(FakeTable())
        status, body = self.call(
            "POST", json.dumps({"type": "view", "id": "chosen", "date": "1999", "junk": "x" * 1000})
        )
        self.assertEqual(status, 200)
        self.assertEqual(body["message"], "Item added successfully as view!")
        (item,) = table.saved
        self.assertEqual(set(item), {"id", "type", "date"})
        self.assertNotEqual(item["id"], "chosen")
        self.assertEqual(body["key"], item["id"])
        datetime.strptime(item["date"], "%Y-%m-%d %H:%M:%S")
        self.assertNotEqual(item["date"], "1999")

    def test_download_is_saved(self):
        table = self.use(FakeTable())
        self.assertEqual(self.call("POST", '{"type": "download"}')[0], 200)
        self.assertEqual(table.saved[0]["type"], "download")

    def test_bad_bodies_are_rejected_and_not_saved(self):
        for body in (None, "", "not json", "null", "[]", '"view"', "{}", '{"type": "x"}', '{"type": ["view"]}'):
            with self.subTest(body=body):
                table = self.use(FakeTable())
                self.assertEqual(self.call("POST", body)[0], 400)
                self.assertEqual(table.saved, [])

    def test_counts_every_page_and_tolerates_old_rows(self):
        now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
        self.use(FakeTable([
            [{"type": "view", "date": now}, {"type": "view", "date": "2001-01-01 00:00:00"}],
            [{"type": "view"}, {"type": "download"}, {"id": "no-type"}],
        ]))
        self.assertEqual(
            self.call("GET"),
            (200, {"total_views": 3, "total_downloads": 1, "current_month_views": 1}),
        )

    def test_other_methods_are_refused(self):
        self.use(FakeTable())
        for method in ("DELETE", "PUT", None):
            with self.subTest(method=method):
                self.assertEqual(self.call(method)[0], 405)


if __name__ == "__main__":
    unittest.main()
