# MySQL Binlog Undo/Redo Test Database

A simple MySQL 8 test environment for learning and testing undo/redo operations using binary logs and checkpoints.

## Overview

This project provides a minimal MySQL 8 setup with:
- A simple database (`undo_redo_test`) with a single table
- Binary logging enabled for tracking all changes
- Test scripts for demonstrating INSERT, UPDATE, DELETE operations
- Transaction testing with COMMIT, ROLLBACK, and SAVEPOINT
- Tools for analyzing binary logs and creating checkpoints

## Database Structure

### Database: `undo_redo_test`

### Table: `test_table`
```sql
CREATE TABLE test_table (
    id INT PRIMARY KEY AUTO_INCREMENT,
    value VARCHAR(255) NOT NULL
) ENGINE=InnoDB;
```

The table has just 2 columns:
- `id`: Auto-incrementing primary key
- `value`: String value for testing

## Quick Start

### Option 1: Using Docker (Recommended)

1. **Start MySQL 8 with Docker Compose:**
   ```bash
   docker-compose up -d
   ```

2. **Wait for MySQL to be ready (about 10-20 seconds):**
   ```bash
   docker-compose logs -f mysql
   # Wait until you see "ready for connections"
   # Press Ctrl+C to exit logs
   ```

3. **Run the test scripts:**
   ```bash
   # Interactive menu
   ./scripts/run_tests.sh

   # Or run specific tests directly
   ./scripts/run_tests.sh 1  # Basic operations
   ./scripts/run_tests.sh 3  # Transaction tests
   ./scripts/run_tests.sh 6  # Run all tests
   ```

4. **Connect to MySQL directly:**
   ```bash
   docker exec -it mysql_binlog_test mysql -uroot -prootpassword undo_redo_test
   ```

5. **Stop MySQL:**
   ```bash
   docker-compose down
   # To also remove data volume:
   docker-compose down -v
   ```

### Option 2: Using Existing MySQL Installation

1. **Apply custom MySQL configuration:**
   ```bash
   # Copy my.cnf to your MySQL config directory, e.g.:
   sudo cp my.cnf /etc/mysql/conf.d/binlog.cnf
   sudo systemctl restart mysql
   ```

2. **Initialize the database:**
   ```bash
   mysql -u root -p < schema.sql
   ```

3. **Run tests:**
   ```bash
   # Set connection parameters if needed
   export MYSQL_HOST=localhost
   export MYSQL_USER=root
   export MYSQL_PASSWORD=your_password

   ./scripts/run_tests.sh
   ```

## Test Scripts

### 1. Basic Operations Test (`01_test_operations.sql`)
Demonstrates basic SQL operations with checkpoints:
- Initial state
- INSERT operations
- UPDATE operations
- DELETE operations

### 2. Binary Log Information (`02_show_binlog.sql`)
Shows information about binary logs:
- List of binlog files
- Current binlog position
- Binlog events

### 3. Transaction Test (`03_transaction_test.sql`)
Demonstrates transaction behavior:
- COMMIT (permanent changes)
- ROLLBACK (undo changes)
- SAVEPOINT (partial rollback)

## Binary Log Analysis

### Using the Python Analyzer

The `binlog_analyzer.py` script provides programmatic access to binlog information:

```bash
# Show all binary log files
python3 scripts/binlog_analyzer.py --action show-logs

# Show current binlog position
python3 scripts/binlog_analyzer.py --action show-status

# Show events from a specific binlog file
python3 scripts/binlog_analyzer.py --action show-events --binlog-file mysql-bin.000001 --limit 100

# Create a checkpoint
python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "Before_Major_Change"

# Show current table state
python3 scripts/binlog_analyzer.py --action show-table
```

### Manual Binary Log Commands

```sql
-- Show all binary logs
SHOW BINARY LOGS;

-- Show current position
SHOW MASTER STATUS;

-- Show events in a specific log
SHOW BINLOG EVENTS IN 'mysql-bin.000001' LIMIT 100;

-- Create a new binlog file (checkpoint)
FLUSH LOGS;

-- Purge old logs (keep last 2 days)
PURGE BINARY LOGS BEFORE DATE(NOW() - INTERVAL 2 DAY);
```

## Understanding Binlog for Undo/Redo

### Binary Log Format

This setup uses `ROW` format binlog with `FULL` row images. This means:
- Every row change is logged with complete before/after images
- Perfect for undo/redo operations
- Can reconstruct exact state at any point in time

### Checkpoint Strategy

A "checkpoint" in this context can mean:
1. **Binlog rotation**: `FLUSH LOGS;` creates a new binlog file
2. **Transaction boundaries**: COMMIT creates a recovery point
3. **Savepoints**: Named points within transactions for partial rollback
4. **Marker records**: Insert timestamp records to mark positions

### Undo/Redo Operations

**Redo (Forward Recovery):**
```bash
# Replay binlog from a checkpoint to current state
mysqlbinlog mysql-bin.000001 | mysql -u root -p undo_redo_test
```

**Undo (Point-in-Time Recovery):**
```bash
# Restore to specific position
mysqlbinlog --stop-position=154 mysql-bin.000001 | mysql -u root -p undo_redo_test
```

**Using mysqlbinlog for analysis:**
```bash
# View binlog in human-readable format
docker exec mysql_binlog_test mysqlbinlog /var/lib/mysql/mysql-bin.000001

# Extract SQL from binlog
docker exec mysql_binlog_test mysqlbinlog --base64-output=DECODE-ROWS -v /var/lib/mysql/mysql-bin.000001
```

## MySQL Configuration Highlights

Key settings in `my.cnf`:
- `log-bin`: Enable binary logging
- `binlog_format = ROW`: Log actual row changes
- `binlog_row_image = FULL`: Log complete before/after images
- `sync_binlog = 1`: Sync to disk immediately (durability)
- `innodb_flush_log_at_trx_commit = 1`: Ensure ACID compliance

## Connection Details (Docker Setup)

- **Host**: localhost
- **Port**: 3306
- **Root Password**: rootpassword
- **Database**: undo_redo_test
- **User**: testuser
- **User Password**: testpassword

## Useful Commands

```bash
# View MySQL logs
docker-compose logs -f mysql

# Execute MySQL commands
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINARY LOGS;"

# Copy binlog files from container
docker cp mysql_binlog_test:/var/lib/mysql/mysql-bin.000001 ./

# Access container shell
docker exec -it mysql_binlog_test bash

# Check binlog status
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"
```

## Example Workflow

1. **Start fresh:**
   ```bash
   docker-compose down -v
   docker-compose up -d
   sleep 20  # Wait for MySQL to start
   ```

2. **Create checkpoint 1:**
   ```bash
   python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "Initial_State"
   ```

3. **Run some operations:**
   ```bash
   ./scripts/run_tests.sh 1
   ```

4. **Create checkpoint 2:**
   ```bash
   python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "After_Basic_Ops"
   ```

5. **Run transaction tests:**
   ```bash
   ./scripts/run_tests.sh 3
   ```

6. **Analyze changes:**
   ```bash
   python3 scripts/binlog_analyzer.py --action show-logs
   python3 scripts/binlog_analyzer.py --action show-events --binlog-file mysql-bin.000001
   ```

## Troubleshooting

### MySQL won't start
- Check logs: `docker-compose logs mysql`
- Verify port 3306 is not in use: `lsof -i :3306`
- Try removing volumes: `docker-compose down -v`

### Can't connect to MySQL
- Wait longer (MySQL takes 10-20 seconds to start)
- Check if container is running: `docker ps`
- Test connection: `docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT 1;"`

### Binlog not working
- Check binlog is enabled: `SHOW VARIABLES LIKE 'log_bin';`
- Verify binlog files exist: `docker exec mysql_binlog_test ls -la /var/lib/mysql/mysql-bin.*`
- Check configuration: `docker exec mysql_binlog_test cat /etc/mysql/conf.d/custom.cnf`

## References

- [MySQL 8.0 Binary Log Documentation](https://dev.mysql.com/doc/refman/8.0/en/binary-log.html)
- [Point-in-Time Recovery](https://dev.mysql.com/doc/refman/8.0/en/point-in-time-recovery.html)
- [mysqlbinlog Utility](https://dev.mysql.com/doc/refman/8.0/en/mysqlbinlog.html)

## License

This is a test project for educational purposes. Use freely.
