package main

import (
	"context"
	"database/sql"
	"os"
	"strings"

	_ "github.com/lib/pq"
	api "github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	util "github.com/pepes0cool/simplicity/util"

	"log"
)

// @title           API Docs
// @version         1.0
// @description     This is a sample server celler server.
// @termsOfService  http://swagger.io/terms/

// @contact.name   API Support
// @contact.url    http://www.swagger.io/support
// @contact.email  support@swagger.io

// @license.name  Apache 2.0
// @license.url   http://www.apache.org/licenses/LICENSE-2.0.html

// @host      localhost:8080
// @BasePath  /api

// @securityDefinitions.basic  BearerAuth

// @externalDocs.description  OpenAPI
// @externalDocs.url          https://swagger.io/resources/open-api/
func main() {
	command := "serve"
	if len(os.Args) > 1 {
		command = strings.TrimSpace(os.Args[1])
	}

	config, err := util.LoadConfig(".")
	if err != nil {
		log.Fatal("cannot load config:", err)
	}

	switch command {
	case "serve":
		if err := config.ValidateForServer(); err != nil {
			log.Fatal("invalid config:", err)
		}
		log.Println("Server Address:", config.ServerAddress)
		conn, err := sql.Open(config.DBDriver, config.DBSource)
		if err != nil {
			log.Fatalf("cannot connect to DB using driver %s and source %s: %v", config.DBDriver, config.DBSource, err)
		}
		defer conn.Close()
		store := db.NewStore(conn)
		server, err := api.NewServer(config, store)
		if err != nil {
			log.Fatal("cannot create server:", err)
		}
		err = server.Start(config.ServerAddress)
		if err != nil {
			log.Fatal("cannot start server:", err)
		}
	case "seed-community":
		if strings.TrimSpace(config.DBDriver) == "" || strings.TrimSpace(config.DBSource) == "" {
			log.Fatal("invalid config: DB_DRIVER and DB_SOURCE are required for seed-community")
		}
		conn, err := sql.Open(config.DBDriver, config.DBSource)
		if err != nil {
			log.Fatalf("cannot connect to DB using driver %s and source %s: %v", config.DBDriver, config.DBSource, err)
		}
		defer conn.Close()
		store := db.NewStore(conn)
		if err := api.RunCommunitySeed(context.Background(), store); err != nil {
			log.Fatal("cannot run community seed:", err)
		}
	default:
		log.Fatalf("unknown command %q; supported commands: serve, seed-community", command)
	}
}
