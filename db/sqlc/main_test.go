package db

import (
	"database/sql"
	"log"
	"os"
	"testing"

	_ "github.com/lib/pq"
)

var testQueries *Queries
var testDB *sql.DB

func TestMain(m *testing.M) {
	dbSource := os.Getenv("DB_SOURCE")
	if dbSource == "" {
		os.Exit(m.Run())
	}

	var err error
	testDB, err = sql.Open("postgres", dbSource)
	if err != nil {
		log.Printf("cannot connect to db: %v", err)
		os.Exit(m.Run())
	}
	if err := testDB.Ping(); err != nil {
		log.Printf("cannot ping db: %v", err)
		os.Exit(m.Run())
	}
	testQueries = New(testDB)
	os.Exit(m.Run())
}
