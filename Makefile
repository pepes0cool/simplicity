createdb:
	docker exec -it simplicity createdb --username=root --owner=root simplicity
dropdb:
	docker exec -it simplicity dropdb simplicity
postgres:
	docker run --name simplicity -p 5433:5432 -e POSTGRES_USER=root -e POSTGRES_PASSWORD=secret -d postgis/postgis:17-3.5
	# docker run --platform linux/amd64 --name simplicity -p 5432:5432 -e POSTGRES_USER=root -e POSTGRES_PASSWORD=secret -d postgis/postgis:17-3.5
migrateup:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose up
migrateup1:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose up 1
migratedown:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose down
migratedown1:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose down 1
sqlc:
	sqlc generate
composeup:
	docker compose down -v && docker compose --env-file app.docker.env up --build -d
server:
	go run main.go
testall:
	go test -v ./... -cover
uml:
	goplantuml -recursive ./. >> class_diagram.uml
seed:
	python seed_data.py
meili:
	docker run -d --name meili-dev -p 7700:7700 -e MEILI_MASTER_KEY=masterKey -v meili_dev_data:/meili_data getmeili/meilisearch:v1.12
.PHONY: testall migratedown migrateup createdb dropdb postgres sqlc server migratedown1 migrateup1 composeup uml seed_ex meili