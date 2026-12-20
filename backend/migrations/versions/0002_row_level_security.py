"""Row-level security on user-owned tables.

Every user-owned table only exposes rows where user_id equals the transaction-local
setting app.user_id (set by app/db.py). FORCE makes the policy apply to the table
owner too. The app must not connect as a superuser (superusers bypass RLS).

Revision ID: 0002
Revises: 0001
"""
from alembic import op

from app.models import RLS_TABLES

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None

_EXPR = "user_id = NULLIF(current_setting('app.user_id', true), '')::uuid"


def upgrade() -> None:
    for table in RLS_TABLES:
        op.execute(f"ALTER TABLE {table} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {table} FORCE ROW LEVEL SECURITY")
        op.execute(f"CREATE POLICY owner_isolation ON {table} USING ({_EXPR}) WITH CHECK ({_EXPR})")


def downgrade() -> None:
    for table in RLS_TABLES:
        op.execute(f"DROP POLICY IF EXISTS owner_isolation ON {table}")
        op.execute(f"ALTER TABLE {table} NO FORCE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {table} DISABLE ROW LEVEL SECURITY")
