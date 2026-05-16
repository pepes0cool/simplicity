createdb:
	docker exec -it simplicity createdb --username=root --owner=root simplicity
dropdb:
	docker exec -it simplicity dropdb simplicity
postgres:
	#docker run --name simplicity -p 5433:5432 -e POSTGRES_USER=root -e POSTGRES_PASSWORD=secret -d postgis/postgis:17-3.5
	 docker run --platform linux/amd64 --name simplicity -p 5432:5432 -e POSTGRES_USER=root -e POSTGRES_PASSWORD=secret -d postgis/postgis:17-3.5
migrateup:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable" -verbose up
migrateup1:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose up 1
migratedown:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose down
migratedown1:
	migrate -path db/migration/ -database "postgresql://root:secret@localhost:5433/simplicity?sslmode=disable" -verbose down 1
sqlc:
	sqlc generate
ENV_FILE ?=
composeup:
	docker compose down -v
	docker compose $(if $(ENV_FILE),--env-file $(ENV_FILE),) up --build -d
server:
	go run main.go
testall:
	CGO_ENABLED=0 go test -v ./...
testcover:
	CGO_ENABLED=0 go test -v -coverprofile=coverage.out ./...
	go tool cover -html=coverage.out

mockstore:
	go run go.uber.org/mock/mockgen -package mock -destination db/mock/store.go github.com/pepes0cool/simplicity/db/sqlc Store
uml:
	goplantuml -recursive ./. >> class_diagram.uml
seed:
	python seed_data.py
seeddev:
	psql "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable" -f db/seed/dev_seed.sql
seedcommunity:
	go run main.go seed-community
testhtml:
	CGO_ENABLED=0 go test ./... -json | go-test-report -o test-report.html
meili:
	docker run -d --name meili-dev -p 7700:7700 -e MEILI_MASTER_KEY=masterKey -v meili_dev_data:/meili_data getmeili/meilisearch:v1.12
.PHONY: testall migratedown migrateup testhtml createdb dropdb postgres sqlc server migratedown1 migrateup1 composeup uml seed_ex seeddev seedcommunity meili

-include dev.local.mk

MOBILE_DIR ?= $(CURDIR)/simplicity_mobile
INFERENCE_DIR ?= $(CURDIR)/../inference_service
FLUTTER_SDK_DIR ?= /Users/derik/flutter

EMULATOR_API_HOST ?= http://10.0.2.2:8080
MAC_IP ?= 192.168.1.100
DEVICE_API_HOST ?= http://$(MAC_IP):8080
API_HOST ?= $(EMULATOR_API_HOST)
GOOGLE_AUTH_API_HOST ?= https://your-ngrok-domain.ngrok-free.app
GOOGLE_AUTH_CLIENT_URL ?= simplicitymobile://callback
FLUTTER_DEVICE ?=
RELEASE_API_HOST ?= https://api.simplicityfitness.site
RELEASE_GOOGLE_AUTH_API_HOST ?= $(RELEASE_API_HOST)
IOS_EXPORT_METHOD ?= app-store
IOS_TMP_WORKSPACE ?= /private/tmp/simplicity-ios-workspace

define RUN_MOBILE
	cd $(MOBILE_DIR) && flutter clean && flutter pub get && flutter run \
		$(if $(FLUTTER_DEVICE),-d $(FLUTTER_DEVICE),) \
		--dart-define=API_HOST=$(1) \
		--dart-define=GOOGLE_AUTH_API_HOST=$(GOOGLE_AUTH_API_HOST) \
		--dart-define=GOOGLE_AUTH_CLIENT_URL=$(GOOGLE_AUTH_CLIENT_URL)
endef

runbe:
	go run main.go

runinf:
	cd $(INFERENCE_DIR) && docker compose up -d --build api

healthinf:
	curl http://localhost:8000/healthz

runsim:
	$(call RUN_MOBILE,$(EMULATOR_API_HOST))

runphone:
	$(call RUN_MOBILE,$(DEVICE_API_HOST))

.PHONY: runbe runinf healthinf runsim runphone build-apk build-ipa build-ipa-sideloadly sanitize-ios-metadata

build-apk:
	cd $(MOBILE_DIR) && flutter clean && flutter build apk --release \
		--dart-define=API_HOST=$(RELEASE_API_HOST) \
		--dart-define=GOOGLE_AUTH_API_HOST=$(RELEASE_GOOGLE_AUTH_API_HOST) \
		--dart-define=GOOGLE_AUTH_CLIENT_URL=$(GOOGLE_AUTH_CLIENT_URL)

build-ipa:
	cd $(MOBILE_DIR) && flutter clean && flutter build ipa --release \
		--export-method=$(IOS_EXPORT_METHOD) \
		--dart-define=API_HOST=$(RELEASE_API_HOST) \
		--dart-define=GOOGLE_AUTH_API_HOST=$(RELEASE_GOOGLE_AUTH_API_HOST) \
		--dart-define=GOOGLE_AUTH_CLIENT_URL=$(GOOGLE_AUTH_CLIENT_URL)

build-ipa-sideloadly:
	rm -rf $(IOS_TMP_WORKSPACE)
	mkdir -p $(IOS_TMP_WORKSPACE)
	rsync -a --delete \
		--exclude '.git' \
		--exclude '.venv' \
		--exclude 'simplicity_mobile/build' \
		--exclude 'simplicity_mobile/.dart_tool' \
		$(CURDIR)/ $(IOS_TMP_WORKSPACE)/
	-xattr -cr $(IOS_TMP_WORKSPACE)/simplicity_mobile/ios/Runner
	-xattr -cr $(IOS_TMP_WORKSPACE)/simplicity_mobile/ios/Flutter
	-xattr -cr $(IOS_TMP_WORKSPACE)/simplicity_mobile/ios/Runner.xcodeproj
	-xattr -cr $(IOS_TMP_WORKSPACE)/simplicity_mobile/ios/Runner.xcworkspace
	-xattr -cr $(FLUTTER_SDK_DIR)/bin/cache/artifacts/engine/ios-release/Flutter.xcframework
	cd $(IOS_TMP_WORKSPACE)/simplicity_mobile && flutter clean && env COPYFILE_DISABLE=1 COPY_EXTENDED_ATTRIBUTES_DISABLE=1 flutter build ios --release \
		--no-codesign \
		--dart-define=API_HOST=$(RELEASE_API_HOST) \
		--dart-define=GOOGLE_AUTH_API_HOST=$(RELEASE_GOOGLE_AUTH_API_HOST) \
		--dart-define=GOOGLE_AUTH_CLIENT_URL=$(GOOGLE_AUTH_CLIENT_URL) && \
		xattr -cr $(IOS_TMP_WORKSPACE)/simplicity_mobile/build/ios/Release-iphoneos/Flutter.framework || true && \
		xattr -cr $(IOS_TMP_WORKSPACE)/simplicity_mobile/build/ios/iphoneos/Runner.app || true && \
		rm -rf $(MOBILE_DIR)/build/ios/sideloadly $(MOBILE_DIR)/build/ios/ipa && \
		mkdir -p $(MOBILE_DIR)/build/ios/sideloadly/Payload $(MOBILE_DIR)/build/ios/ipa && \
		cp -R $(IOS_TMP_WORKSPACE)/simplicity_mobile/build/ios/iphoneos/Runner.app $(MOBILE_DIR)/build/ios/sideloadly/Payload/Runner.app && \
		cd $(MOBILE_DIR)/build/ios/sideloadly && zip -qry ../ipa/Simplicity-sideloadly.ipa Payload

sanitize-ios-metadata:
	-xattr -cr $(MOBILE_DIR)/ios/Runner
	-xattr -cr $(MOBILE_DIR)/ios/Flutter
	-xattr -cr $(MOBILE_DIR)/ios/Runner.xcodeproj
	-xattr -cr $(MOBILE_DIR)/ios/Runner.xcworkspace
	-xattr -cr $(FLUTTER_SDK_DIR)/bin/cache/artifacts/engine/ios-release/Flutter.xcframework
