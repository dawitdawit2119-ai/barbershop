#!/usr/bin/env bash
set -e

echo "=================================================="
echo " Barbershop OS - Automated Test Suite Runner"
echo "=================================================="

cd "$(dirname "$0")/../backend"

echo "Running Spring Boot unit and integration tests..."
./gradlew test --info

echo "=================================================="
echo "✅ All tests passed successfully!"
echo "=================================================="
