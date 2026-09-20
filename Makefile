.PHONY: setup up down up-docker boot-backend run-flutter run-admin-web test install-web run-emulator seed-media generate-demo-images

setup:
	@echo "Setting up Barbershop OS project environment..."
	docker compose pull

up:
	@echo "Starting PostgreSQL, Redis, and MinIO storage..."
	docker compose up -d postgres redis minio

up-docker:
	@echo "Starting full stack in Docker (infra + backend + admin web)..."
	docker compose up -d --build

down:
	@echo "Stopping all Docker services..."
	docker compose down

generate-demo-images:
	python3 scripts/generate-demo-images.py

# Rebuild backend so DemoMediaSeeder uploads classpath demo-media/* → MinIO
# and attaches public URLs to haircut history / style catalog / receipt rows.
seed-media: generate-demo-images
	@echo "Building backend jar with demo-media and restarting container..."
	cd backend && ./gradlew bootJar -x test --no-daemon
	mkdir -p backend/docker-dist && cp backend/build/libs/barbershop-backend-*.jar backend/docker-dist/app.jar
	docker build -f backend/Dockerfile.local -t barber-shop-backend:local backend
	-docker rm -f barbershop-backend
	docker run -d --name barbershop-backend --network barber-shop_default \
	  -e DB_HOST=postgres -e DB_PORT=5432 -e DB_NAME=barbershop_db \
	  -e DB_USER=barbershop_user -e DB_PASSWORD=barbershop_password \
	  -e REDIS_HOST=redis -e REDIS_PORT=6379 \
	  -e MINIO_ENDPOINT=http://minio:9000 \
	  -e MINIO_PUBLIC_ENDPOINT=http://localhost:9010 \
	  -e MINIO_ACCESS_KEY=minioadmin -e MINIO_SECRET_KEY=minioadminpassword \
	  -e MINIO_DEMO_SEED=true \
	  -p 8090:8080 \
	  barber-shop-backend:local
	@echo "Watch for: Demo media seeded via backend → MinIO"

run-emulator:
	@echo "Launching Android emulator (Pixel 9 Pro)..."
	flutter emulators --launch Pixel_9_Pro

boot-backend:
	@echo "Starting Spring Boot backend (local profile → Docker postgres:5436)..."
	cd backend && ./gradlew bootRun --args='--spring.profiles.active=local'

run-flutter:
	@echo "Launching Flutter multi-platform application..."
	cd frontend && flutter run -d chrome

install-web:
	@echo "Installing Next.js admin dashboard dependencies..."
	cd admin-web && pnpm install

run-admin-web:
	@echo "Starting Next.js admin dashboard on http://localhost:3000"
	cd admin-web && pnpm run dev

test:
	@echo "Running backend unit and integration tests..."
	cd backend && ./gradlew test
