package db

import "context"

// ExecRaw executes a raw SQL script against the underlying database connection.
// It is intentionally exposed only on SQLStore so higher layers can opt into
// bootstrap operations without widening the Store interface used by tests/mocks.
func (store *SQLStore) ExecRaw(ctx context.Context, script string) error {
	_, err := store.db.ExecContext(ctx, script)
	return err
}
