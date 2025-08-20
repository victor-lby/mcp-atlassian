#!/bin/bash

# Development testing script for MCP Atlassian
# This script runs various test scenarios for local development

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
TEST_TYPE="unit"
VERBOSE=false
REAL_DATA=false
WRITE_TESTS=false

# Parse command line arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --unit)
      TEST_TYPE="unit"
      shift
      ;;
    --integration)
      TEST_TYPE="integration"
      shift
      ;;
    --real-api)
      TEST_TYPE="real-api"
      REAL_DATA=true
      shift
      ;;
    --all)
      TEST_TYPE="all"
      shift
      ;;
    --verbose)
      VERBOSE=true
      shift
      ;;
    --with-write-tests)
      WRITE_TESTS=true
      shift
      ;;
    --help)
      echo "Usage: $0 [options]"
      echo "Options:"
      echo "  --unit             Run unit tests only (default)"
      echo "  --integration      Run integration tests only"
      echo "  --real-api         Run real API tests (requires .env configuration)"
      echo "  --all              Run all test suites"
      echo "  --verbose          Enable verbose output"
      echo "  --with-write-tests Include tests that modify data"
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

echo -e "${BLUE}🧪 MCP Atlassian Development Testing${NC}"
echo "===================================="

# Set verbosity
PYTEST_ARGS=""
if [ "$VERBOSE" = true ]; then
    PYTEST_ARGS="-vv"
else
    PYTEST_ARGS="-v"
fi

# Function to run unit tests
run_unit_tests() {
    echo -e "${BLUE}🔬 Running Unit Tests...${NC}"
    docker-compose --profile test run --rm test-runner pytest tests/unit/ $PYTEST_ARGS
}

# Function to run integration tests
run_integration_tests() {
    echo -e "${BLUE}🔗 Running Integration Tests...${NC}"
    docker-compose --profile test run --rm test-runner pytest tests/integration/ $PYTEST_ARGS
}

# Function to run real API tests
run_real_api_tests() {
    echo -e "${BLUE}🌐 Running Real API Tests...${NC}"
    
    # Check if .env exists
    if [ ! -f ".env" ]; then
        echo -e "${RED}❌ .env file not found. Real API tests require configuration.${NC}"
        echo "   Copy env.template to .env and configure your Atlassian credentials."
        exit 1
    fi
    
    # Set environment for real data testing
    export USE_REAL_DATA=true
    
    if [ "$WRITE_TESTS" = true ]; then
        echo -e "${YELLOW}⚠️  WARNING: Write tests will create/modify data in your Atlassian instance!${NC}"
        echo "   Press Ctrl+C to cancel, or wait 5 seconds to continue..."
        sleep 5
        docker-compose --profile test run --rm -e USE_REAL_DATA=true test-runner \
            bash -c "./scripts/test_with_real_data.sh --api-only --with-write-tests"
    else
        docker-compose --profile test run --rm -e USE_REAL_DATA=true test-runner \
            bash -c "./scripts/test_with_real_data.sh --api-only"
    fi
}

# Function to test service health
test_service_health() {
    echo -e "${BLUE}🏥 Testing Service Health...${NC}"
    
    # Start service if not running
    if ! docker-compose ps mcp-atlassian | grep -q "Up"; then
        echo "   Starting MCP service..."
        docker-compose up -d mcp-atlassian
        sleep 10
    fi
    
    # Test HTTP endpoint
    if curl -s http://localhost:9000/sse > /dev/null; then
        echo -e "${GREEN}✅ HTTP endpoint is responding${NC}"
    else
        echo -e "${RED}❌ HTTP endpoint is not responding${NC}"
        echo "   Check logs: docker-compose logs mcp-atlassian"
        return 1
    fi
    
    # Test basic MCP protocol (if possible)
    echo "   Testing MCP protocol communication..."
    # This would require an MCP client to properly test
    echo -e "${YELLOW}⚠️  MCP protocol test requires an MCP client${NC}"
}

# Run tests based on type
case $TEST_TYPE in
    "unit")
        run_unit_tests
        ;;
    "integration")
        run_integration_tests
        ;;
    "real-api")
        run_real_api_tests
        ;;
    "all")
        echo -e "${BLUE}🎯 Running All Test Suites...${NC}"
        run_unit_tests
        echo ""
        run_integration_tests
        echo ""
        test_service_health
        echo ""
        if [ "$REAL_DATA" = true ]; then
            run_real_api_tests
        else
            echo -e "${YELLOW}⚠️  Skipping real API tests (use --real-api to enable)${NC}"
        fi
        ;;
esac

echo ""
echo -e "${GREEN}🎉 Testing completed!${NC}"
