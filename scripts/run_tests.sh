#!/bin/bash
# Test runner script for MySQL binlog undo/redo testing

set -e

# MySQL connection parameters
MYSQL_HOST="${MYSQL_HOST:-localhost}"
MYSQL_USER="${MYSQL_USER:-root}"
MYSQL_PASSWORD="${MYSQL_PASSWORD:-rootpassword}"
MYSQL_PORT="${MYSQL_PORT:-3306}"
MYSQL_DB="undo_redo_test"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

echo_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

echo_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if MySQL is accessible
check_mysql() {
    echo_info "Checking MySQL connection..."
    if mysql -h"$MYSQL_HOST" -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" -P"$MYSQL_PORT" -e "SELECT 1;" > /dev/null 2>&1; then
        echo_info "MySQL connection successful!"
        return 0
    else
        echo_error "Cannot connect to MySQL. Is the server running?"
        echo_error "Host: $MYSQL_HOST, Port: $MYSQL_PORT, User: $MYSQL_USER"
        return 1
    fi
}

# Run a SQL script
run_sql_script() {
    local script_file=$1
    local script_name=$(basename "$script_file")

    echo_info "Running script: $script_name"
    mysql -h"$MYSQL_HOST" -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" -P"$MYSQL_PORT" < "$script_file"

    if [ $? -eq 0 ]; then
        echo_info "Script $script_name completed successfully!"
    else
        echo_error "Script $script_name failed!"
        return 1
    fi
}

# Main menu
show_menu() {
    echo ""
    echo "=================================="
    echo "MySQL Binlog Undo/Redo Test Suite"
    echo "=================================="
    echo "1) Test basic operations (INSERT/UPDATE/DELETE)"
    echo "2) Show binary log information"
    echo "3) Test transactions (COMMIT/ROLLBACK/SAVEPOINT)"
    echo "4) Show current table state"
    echo "5) Create checkpoint"
    echo "6) Run all tests"
    echo "0) Exit"
    echo ""
}

# Main script
main() {
    # Check MySQL connection first
    if ! check_mysql; then
        echo_warning "Make sure MySQL is running. If using Docker:"
        echo_warning "  docker-compose up -d"
        exit 1
    fi

    if [ "$1" ]; then
        # Non-interactive mode
        case $1 in
            1) run_sql_script "scripts/01_test_operations.sql" ;;
            2) run_sql_script "scripts/02_show_binlog.sql" ;;
            3) run_sql_script "scripts/03_transaction_test.sql" ;;
            4) mysql -h"$MYSQL_HOST" -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" -P"$MYSQL_PORT" -e "SELECT * FROM undo_redo_test.test_table;" ;;
            5) python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "Manual_Checkpoint_$(date +%s)" ;;
            6)
                run_sql_script "scripts/01_test_operations.sql"
                run_sql_script "scripts/02_show_binlog.sql"
                run_sql_script "scripts/03_transaction_test.sql"
                ;;
            *) echo_error "Invalid option: $1" ;;
        esac
    else
        # Interactive mode
        while true; do
            show_menu
            read -p "Enter your choice: " choice

            case $choice in
                1) run_sql_script "scripts/01_test_operations.sql" ;;
                2) run_sql_script "scripts/02_show_binlog.sql" ;;
                3) run_sql_script "scripts/03_transaction_test.sql" ;;
                4)
                    echo_info "Current table state:"
                    mysql -h"$MYSQL_HOST" -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" -P"$MYSQL_PORT" -e "SELECT * FROM undo_redo_test.test_table;"
                    ;;
                5)
                    read -p "Enter checkpoint name: " cp_name
                    python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "$cp_name"
                    ;;
                6)
                    echo_info "Running all tests..."
                    run_sql_script "scripts/01_test_operations.sql"
                    run_sql_script "scripts/02_show_binlog.sql"
                    run_sql_script "scripts/03_transaction_test.sql"
                    echo_info "All tests completed!"
                    ;;
                0)
                    echo_info "Exiting..."
                    exit 0
                    ;;
                *)
                    echo_error "Invalid option: $choice"
                    ;;
            esac
        done
    fi
}

main "$@"
