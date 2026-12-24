.PHONY: setup analyze format test build native schema verify clean

setup:            ## Install Dart + Python helper deps
	flutter pub get
	pip install -r scripts/requirements.txt

analyze:          ## Static analysis (also run in CI)
	flutter analyze

format:           ## Format Dart sources
	dart format lib test

test:             ## Unit tests
	flutter test

build:            ## Release APK
	flutter build apk --release

native:           ## Build Rust engine (place libdb_core.so per README_FLUTTER.md)
	cd rust-core && cargo build --release

schema:           ## Rebuild database schema / create DB
	python scripts/build_schema.py
	python scripts/create_database.py

verify:           ## Project verification scripts
	python scripts/verify_core.py
	python scripts/verify_extensions.py
	python scripts/verify_icons.py
	python scripts/test_validators.py

clean:
	flutter clean
	cd rust-core && cargo clean
