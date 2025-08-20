#!/bin/bash

# Development build script for MCP Atlassian
# This script builds and runs the local version with your changes

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
BUILD_ONLY=false
RUN_TESTS=false
CLEAN_BUILD=false
SERVICE="mcp-atlassian"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --build-only)
      BUILD_ONLY=true
      shift
      ;;
    --with-tests)
      RUN_TESTS=true
      shift
      ;;
    --clean)
      CLEAN_BUILD=true
      shift
      ;;
    --service)
      SERVICE="$2"
      shift
      shift
      ;;
    --help)
      echo "Usage: $0 [options]"
      echo "Options:"
      echo "  --build-only       Build the image but don't start services"
      echo "  --with-tests       Run tests after building"
      echo "  --clean            Clean build (no cache)"
      echo "  --service NAME     Specify service to build/run (default: mcp-atlassian)"
      echo "  --help             Show this help message"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      echo "Use --help for usage information"
      exit 1
      ;;
  esac
done

echo -e "${BLUE}🚀 MCP Atlassian Development Build${NC}"
echo "=================================="

# Check if .env file exists
if [ ! -f ".env" ]; then
    echo -e "${YELLOW}⚠️  Warning: .env file not found${NC}"
    if [ -f "env.template" ]; then
        echo -e "${BLUE}📋 Found env.template. Copy it to .env and configure your settings:${NC}"
        echo "   cp env.template .env"
        echo "   # Edit .env with your Atlassian credentials"
    fi
    echo ""
fi

# Clean build if requested
if [ "$CLEAN_BUILD" = true ]; then
    echo -e "${YELLOW}🧹 Cleaning Docker build cache...${NC}"
    docker system prune -f
    docker-compose down --volumes --remove-orphans
fi

# Build the service
echo -e "${BLUE}🔨 Building $SERVICE...${NC}"
if [ "$CLEAN_BUILD" = true ]; then
    docker-compose build --no-cache "$SERVICE"
else
    docker-compose build "$SERVICE"
fi

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Build completed successfully${NC}"
else
    echo -e "${RED}❌ Build failed${NC}"
    exit 1
fi

# Exit if build-only is requested
if [ "$BUILD_ONLY" = true ]; then
    echo -e "${GREEN}🎯 Build-only mode: Stopping here${NC}"
    exit 0
fi

# Run tests if requested
if [ "$RUN_TESTS" = true ]; then
    echo -e "${BLUE}🧪 Running tests...${NC}"
    docker-compose --profile test run --rm test-runner
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✅ Tests passed${NC}"
    else
        echo -e "${RED}❌ Tests failed${NC}"
        exit 1
    fi
fi

# Start the service
echo -e "${BLUE}🚀 Starting $SERVICE...${NC}"
docker-compose up -d "$SERVICE"

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Service started successfully${NC}"
    echo ""
    echo -e "${BLUE}📡 Service Information:${NC}"
    echo "   • Container: $(docker-compose ps -q $SERVICE)"
    echo "   • HTTP Endpoint: http://localhost:9000/sse"
    echo "   • Logs: docker-compose logs -f $SERVICE"
    echo "   • Stop: docker-compose down"
    echo ""
    echo -e "${BLUE}🔍 Health Check:${NC}"
    sleep 5
    if curl -s http://localhost:9000/sse > /dev/null; then
        echo -e "${GREEN}✅ Service is responding${NC}"
    else
        echo -e "${YELLOW}⚠️  Service may still be starting up...${NC}"
        echo "   Check logs: docker-compose logs $SERVICE"
    fi
else
    echo -e "${RED}❌ Failed to start service${NC}"
    exit 1
fi
