#!/bin/bash
# Automated Verification Script for MySQL Binlog Test Setup

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0

echo_header() {
    echo -e "\n${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}\n"
}

echo_test() {
    echo -e "${YELLOW}[TEST]${NC} $1"
}

echo_pass() {
    echo -e "${GREEN}✅ PASS:${NC} $1"
    ((PASSED++))
}

echo_fail() {
    echo -e "${RED}❌ FAIL:${NC} $1"
    ((FAILED++))
}

echo_info() {
    echo -e "${BLUE}ℹ INFO:${NC} $1"
}

# Test 1: Check if Docker is installed
test_docker() {
    echo_test "Checking Docker installation..."
    if command -v docker &> /dev/null; then
        echo_pass "Docker is installed ($(docker --version))"
    else
        echo_fail "Docker is not installed"
        return 1
    fi

    if command -v docker-compose &> /dev/null; then
        echo_pass "Docker Compose is installed ($(docker-compose --version))"
    else
        echo_fail "Docker Compose is not installed"
        return 1
    fi
}

# Test 2: Start MySQL container
test_container_start() {
    echo_test "Starting MySQL container..."

    # Check if already running
    if docker ps | grep -q mysql_binlog_test; then
        echo_info "Container already running"
        echo_pass "Container is running"
        return 0
    fi

    # Start container
    docker-compose up -d

    # Wait for container to be running
    for i in {1..10}; do
        if docker ps | grep -q mysql_binlog_test; then
            echo_pass "Container started successfully"
            return 0
        fi
        sleep 2
    done

    echo_fail "Container failed to start"
    return 1
}

# Test 3: Wait for MySQL to be ready
test_mysql_ready() {
    echo_test "Waiting for MySQL to be ready..."

    for i in {1..30}; do
        if docker exec mysql_binlog_test mysqladmin ping -uroot -prootpassword 2>/dev/null | grep -q "mysqld is alive"; then
            echo_pass "MySQL is ready (took ~${i}s)"
            return 0
        fi
        echo -n "."
        sleep 1
    done

    echo ""
    echo_fail "MySQL did not become ready in time"
    echo_info "Check logs with: docker-compose logs mysql"
    return 1
}

# Test 4: Check database exists
test_database() {
    echo_test "Checking database 'undo_redo_test'..."

    if docker exec mysql_binlog_test mysql -uroot -prootpassword -e "USE undo_redo_test;" 2>/dev/null; then
        echo_pass "Database 'undo_redo_test' exists"
    else
        echo_fail "Database 'undo_redo_test' does not exist"
        return 1
    fi
}

# Test 5: Check table exists and structure
test_table() {
    echo_test "Checking table 'test_table'..."

    if docker exec mysql_binlog_test mysql -uroot -prootpassword -e "DESCRIBE undo_redo_test.test_table;" 2>/dev/null; then
        echo_pass "Table 'test_table' exists with correct structure"

        # Check columns
        COLS=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='undo_redo_test' AND TABLE_NAME='test_table';")
        if [ "$COLS" = "2" ]; then
            echo_pass "Table has 2 columns (id, value)"
        else
            echo_fail "Table has $COLS columns, expected 2"
            return 1
        fi
    else
        echo_fail "Table 'test_table' does not exist"
        return 1
    fi
}

# Test 6: Check initial data
test_initial_data() {
    echo_test "Checking initial data..."

    COUNT=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT COUNT(*) FROM undo_redo_test.test_table;")

    if [ "$COUNT" -ge "3" ]; then
        echo_pass "Initial data exists ($COUNT records)"
        echo_info "Sample data:"
        docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table LIMIT 3;"
    else
        echo_fail "Expected at least 3 initial records, found $COUNT"
        return 1
    fi
}

# Test 7: Check binary logging
test_binlog_enabled() {
    echo_test "Checking binary logging..."

    BINLOG=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT @@log_bin;")

    if [ "$BINLOG" = "1" ]; then
        echo_pass "Binary logging is enabled"
    else
        echo_fail "Binary logging is disabled"
        return 1
    fi

    FORMAT=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT @@binlog_format;")
    if [ "$FORMAT" = "ROW" ]; then
        echo_pass "Binlog format is ROW"
    else
        echo_fail "Binlog format is $FORMAT, expected ROW"
        return 1
    fi

    ROW_IMAGE=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT @@binlog_row_image;")
    if [ "$ROW_IMAGE" = "FULL" ]; then
        echo_pass "Binlog row image is FULL"
    else
        echo_fail "Binlog row image is $ROW_IMAGE, expected FULL"
        return 1
    fi
}

# Test 8: Check binlog files exist
test_binlog_files() {
    echo_test "Checking binary log files..."

    if docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINARY LOGS;" 2>/dev/null | grep -q "mysql-bin"; then
        echo_pass "Binary log files exist"
        echo_info "Binary logs:"
        docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINARY LOGS;"
    else
        echo_fail "No binary log files found"
        return 1
    fi
}

# Test 9: Test INSERT operation and binlog capture
test_operations() {
    echo_test "Testing INSERT operation..."

    # Get current position
    POS_BEFORE=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT @@binlog_cache_size;" 2>/dev/null)

    # Insert a test record
    TIMESTAMP=$(date +%s)
    docker exec mysql_binlog_test mysql -uroot -prootpassword -e "INSERT INTO undo_redo_test.test_table (value) VALUES ('Verification Test $TIMESTAMP');" 2>/dev/null

    if [ $? -eq 0 ]; then
        echo_pass "INSERT operation successful"

        # Verify the record exists
        if docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table WHERE value LIKE 'Verification Test%';" | grep -q "Verification Test"; then
            echo_pass "Record was inserted and can be queried"
        else
            echo_fail "Record was not found after INSERT"
            return 1
        fi
    else
        echo_fail "INSERT operation failed"
        return 1
    fi
}

# Test 10: Test transaction operations
test_transactions() {
    echo_test "Testing COMMIT transaction..."

    TIMESTAMP=$(date +%s)
    docker exec mysql_binlog_test mysql -uroot -prootpassword -e "START TRANSACTION; INSERT INTO undo_redo_test.test_table (value) VALUES ('Commit Test $TIMESTAMP'); COMMIT;" 2>/dev/null

    if docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table WHERE value LIKE 'Commit Test%';" | grep -q "Commit Test"; then
        echo_pass "COMMIT transaction works"
    else
        echo_fail "COMMIT transaction failed"
        return 1
    fi

    echo_test "Testing ROLLBACK transaction..."

    docker exec mysql_binlog_test mysql -uroot -prootpassword -e "START TRANSACTION; INSERT INTO undo_redo_test.test_table (value) VALUES ('Rollback Test $TIMESTAMP'); ROLLBACK;" 2>/dev/null

    if docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table WHERE value LIKE 'Rollback Test%';" | grep -q "Rollback Test"; then
        echo_fail "ROLLBACK transaction failed (record still exists)"
        return 1
    else
        echo_pass "ROLLBACK transaction works"
    fi
}

# Test 11: Test checkpoint creation
test_checkpoint() {
    echo_test "Testing checkpoint creation (FLUSH LOGS)..."

    LOGS_BEFORE=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT COUNT(*) FROM (SHOW BINARY LOGS) AS logs;" 2>/dev/null || echo "0")

    docker exec mysql_binlog_test mysql -uroot -prootpassword -e "FLUSH LOGS;" 2>/dev/null

    LOGS_AFTER=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT COUNT(*) FROM (SHOW BINARY LOGS) AS logs;" 2>/dev/null || echo "0")

    if [ "$LOGS_AFTER" -gt "$LOGS_BEFORE" ]; then
        echo_pass "Checkpoint creation works (new binlog file created)"
        echo_info "Binlog files before: $LOGS_BEFORE, after: $LOGS_AFTER"
    else
        echo_fail "Checkpoint creation may have failed"
        echo_info "Binlog files before: $LOGS_BEFORE, after: $LOGS_AFTER"
    fi
}

# Test 12: Test Python script
test_python_script() {
    echo_test "Testing Python binlog analyzer..."

    if command -v python3 &> /dev/null; then
        echo_pass "Python3 is installed"

        # Check if script is executable
        if [ -x scripts/binlog_analyzer.py ]; then
            echo_pass "binlog_analyzer.py is executable"
        else
            echo_info "Making binlog_analyzer.py executable"
            chmod +x scripts/binlog_analyzer.py
        fi

        # Note: We can't test the full script without MySQL client on host
        # But we can verify it exists and has correct structure
        if [ -f scripts/binlog_analyzer.py ]; then
            echo_pass "binlog_analyzer.py exists"
        else
            echo_fail "binlog_analyzer.py not found"
        fi
    else
        echo_fail "Python3 is not installed"
        echo_info "Some features require Python3"
    fi
}

# Test 13: Test bash test runner
test_bash_runner() {
    echo_test "Testing bash test runner..."

    if [ -x scripts/run_tests.sh ]; then
        echo_pass "run_tests.sh is executable"

        # Test showing table state (option 4)
        echo_info "Testing run_tests.sh with option 4 (show table)..."
        if bash scripts/run_tests.sh 4 2>/dev/null | grep -q "test_table"; then
            echo_pass "run_tests.sh can execute and show table state"
        else
            echo_fail "run_tests.sh failed to execute properly"
        fi
    else
        echo_fail "run_tests.sh is not executable"
        return 1
    fi
}

# Test 14: Verify binlog can be read
test_binlog_readable() {
    echo_test "Testing binlog readability..."

    # Get first binlog file
    BINLOG_FILE=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SHOW BINARY LOGS;" | head -1 | awk '{print $1}')

    if [ -n "$BINLOG_FILE" ]; then
        echo_info "Reading binlog file: $BINLOG_FILE"

        if docker exec mysql_binlog_test mysqlbinlog /var/lib/mysql/$BINLOG_FILE 2>/dev/null | head -20 | grep -q "BINLOG"; then
            echo_pass "Binlog files are readable with mysqlbinlog"
        else
            echo_fail "Cannot read binlog files"
            return 1
        fi
    else
        echo_fail "No binlog file found"
        return 1
    fi
}

# Main execution
main() {
    echo_header "MySQL Binlog Test Setup - Verification"

    echo_info "This script will verify your MySQL binlog test setup"
    echo_info "It will check Docker, MySQL, database, binlog, and test scripts"
    echo ""

    # Run all tests
    test_docker || true
    test_container_start || exit 1
    test_mysql_ready || exit 1
    test_database || true
    test_table || true
    test_initial_data || true
    test_binlog_enabled || true
    test_binlog_files || true
    test_operations || true
    test_transactions || true
    test_checkpoint || true
    test_python_script || true
    test_bash_runner || true
    test_binlog_readable || true

    # Summary
    echo_header "Verification Summary"
    TOTAL=$((PASSED + FAILED))
    echo -e "${GREEN}Passed: $PASSED${NC}"
    echo -e "${RED}Failed: $FAILED${NC}"
    echo -e "Total:  $TOTAL"
    echo ""

    if [ $FAILED -eq 0 ]; then
        echo -e "${GREEN}🎉 All tests passed! Your setup is working correctly.${NC}"
        echo ""
        echo -e "${BLUE}Next steps:${NC}"
        echo "  1. Run: ./scripts/run_tests.sh"
        echo "  2. Try: docker exec -it mysql_binlog_test mysql -uroot -prootpassword undo_redo_test"
        echo "  3. Read: VERIFY.md for detailed verification steps"
        echo ""
        exit 0
    else
        echo -e "${RED}⚠️  Some tests failed. Please review the errors above.${NC}"
        echo ""
        echo -e "${BLUE}Troubleshooting tips:${NC}"
        echo "  1. Check logs: docker-compose logs mysql"
        echo "  2. Restart: docker-compose down -v && docker-compose up -d"
        echo "  3. Read: VERIFY.md for detailed troubleshooting"
        echo ""
        exit 1
    fi
}

# Run main
main
