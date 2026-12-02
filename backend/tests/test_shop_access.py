from datetime import date
from unittest.mock import MagicMock

import pytest
from fastapi import HTTPException

from src.account_routes import can_access_shop, require_shop_access


@pytest.mark.parametrize(("dob", "today", "allowed"), [
    (None, "2026-12-01", False),
    ("1850-01-01", "2026-12-01", False),
    ("2008-12-02", "2026-12-01", False),
    ("2008-12-01", "2026-12-01", True),
    ("2008-11-30", "2026-12-01", True),
    ("2008-02-29", "2026-02-28", False),
    ("2008-02-29", "2026-03-01", True),
])
def test_shop_age_boundary(dob, today, allowed):
    birthday = date.fromisoformat(dob) if dob else None
    assert can_access_shop(birthday, date.fromisoformat(today)) is allowed


@pytest.mark.parametrize(("account", "status"), [(None, 401), ({"dob": None}, 403)])
def test_missing_account_or_age_cannot_purchase(account, status):
    cursor = MagicMock()
    cursor.fetchone.return_value = account
    with pytest.raises(HTTPException) as error:
        require_shop_access(cursor, 7)
    assert error.value.status_code == status
    assert cursor.execute.call_count == 1
    assert cursor.execute.call_args.args[0].startswith("SELECT ")
