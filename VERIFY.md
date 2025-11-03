# Verification Guide - MySQL Binlog Test Setup

This guide walks you through verifying that everything works correctly.

## Step 1: Start MySQL Container

```bash
# Start the container
docker-compose up -d

# Expected output:
# Creating network "undo_redo_test_default" with the default driver
# Creating volume "undo_redo_test_mysql_data" with local driver
# Creating mysql_binlog_test ... done
```

**Verify it's running:**
```bash
docker ps | grep mysql_binlog_test
```

You should see a container named `mysql_binlog_test` with status "Up".

## Step 2: Wait for MySQL to Start

```bash
# Watch logs until you see "ready for connections"
docker-compose logs -f mysql

# Look for these lines:
# mysql_binlog_test | [Server] /usr/sbin/mysqld: ready for connections.
# mysql_binlog_test | [Server] Version: '8.0.x'  socket: '/var/run/mysqld/mysqld.sock'  port: 3306

# Press Ctrl+C to exit
```

Or check health status:
```bash
docker inspect mysql_binlog_test | grep -A 5 '"Health"'
```

## Step 3: Verify Database and Table Exist

```bash
# Connect and check database
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW DATABASES;"

# You should see 'undo_redo_test' in the list
```

```bash
# Check the table
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "USE undo_redo_test; SHOW TABLES;"

# Should show: test_table
```

```bash
# Check table structure
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "DESCRIBE undo_redo_test.test_table;"

# Should show:
# +-------+--------------+------+-----+---------+----------------+
# | Field | Type         | Null | Key | Default | Extra          |
# +-------+--------------+------+-----+---------+----------------+
# | id    | int          | NO   | PRI | NULL    | auto_increment |
# | value | varchar(255) | NO   |     | NULL    |                |
# +-------+--------------+------+-----+---------+----------------+
```

```bash
# Check initial data (should have 3 records)
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table;"

# Expected output:
# +----+-------------------+
# | id | value             |
# +----+-------------------+
# |  1 | Initial record 1  |
# |  2 | Initial record 2  |
# |  3 | Initial record 3  |
# +----+-------------------+
```

## Step 4: Verify Binary Logging is Enabled

```bash
# Check if binlog is enabled
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW VARIABLES LIKE 'log_bin';"

# Should show:
# +---------------+-------+
# | Variable_name | Value |
# +---------------+-------+
# | log_bin       | ON    |
# +---------------+-------+
```

```bash
# Check binlog format
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW VARIABLES LIKE 'binlog_format';"

# Should show:
# +---------------+-------+
# | Variable_name | Value |
# +---------------+-------+
# | binlog_format | ROW   |
# +---------------+-------+
```

```bash
# List binary log files
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINARY LOGS;"

# Should show at least one binlog file:
# +------------------+-----------+-----------+
# | Log_name         | File_size | Encrypted |
# +------------------+-----------+-----------+
# | mysql-bin.000001 |       xxx | No        |
# +------------------+-----------+-----------+
```

```bash
# Check current binlog position
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"

# Should show current file and position:
# +------------------+----------+--------------+------------------+
# | File             | Position | Binlog_Do_DB | Binlog_Ignore_DB |
# +------------------+----------+--------------+------------------+
# | mysql-bin.000001 |      xxx |              |                  |
# +------------------+----------+--------------+------------------+
```

## Step 5: Test Basic Operations

```bash
# Run the test operations script
./scripts/run_tests.sh 1

# Or directly:
docker exec -it mysql_binlog_test mysql -uroot -prootpassword < scripts/01_test_operations.sql
```

**Expected output:** You should see:
- Initial state (3 records)
- After INSERT (5 records)
- After UPDATE (1 record modified)
- After DELETE (4 records remaining)

## Step 6: Verify Binlog Captured the Changes

```bash
# Check binlog events
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINLOG EVENTS IN 'mysql-bin.000001' LIMIT 20;"
```

You should see events for:
- BEGIN (transaction start)
- Table_map (table metadata)
- Write_rows (INSERTs)
- Update_rows (UPDATEs)
- Delete_rows (DELETEs)
- Xid (transaction commit)

## Step 7: Test Transaction Operations

```bash
# Run transaction test
./scripts/run_tests.sh 3

# Or directly:
docker exec -it mysql_binlog_test mysql -uroot -prootpassword < scripts/03_transaction_test.sql
```

**Expected behavior:**
1. Transaction 1 (COMMIT) - changes should persist
2. Transaction 2 (ROLLBACK) - changes should be undone
3. Transaction 3 (SAVEPOINT) - partial rollback should work

## Step 8: Test Python Binlog Analyzer

First, check if Python and MySQL client are available:

```bash
# Check Python
python3 --version

# Check MySQL client (should be available via Docker)
docker exec mysql_binlog_test which mysql
```

Now test the analyzer:

```bash
# Show all binlog files
python3 scripts/binlog_analyzer.py --action show-logs

# Show current status
python3 scripts/binlog_analyzer.py --action show-status

# Show table state
python3 scripts/binlog_analyzer.py --action show-table

# Create a checkpoint
python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "Test_Checkpoint"
```

**Note:** If Python script can't connect, you can run it inside the container:
```bash
# Copy script to container
docker cp scripts/binlog_analyzer.py mysql_binlog_test:/tmp/

# Install Python in container (if needed)
docker exec mysql_binlog_test bash -c "apt-get update && apt-get install -y python3"

# Run inside container
docker exec mysql_binlog_test python3 /tmp/binlog_analyzer.py --action show-table --host localhost
```

## Step 9: Test Checkpoint Creation

```bash
# Method 1: Using Python tool
python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "Checkpoint_1"

# Method 2: Manually flush logs
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "FLUSH LOGS; SHOW BINARY LOGS;"
```

After creating a checkpoint, you should see a new binlog file (e.g., mysql-bin.000002).

## Step 10: View Binlog in Human-Readable Format

```bash
# View binlog content
docker exec mysql_binlog_test mysqlbinlog /var/lib/mysql/mysql-bin.000001

# View with row details (decoded)
docker exec mysql_binlog_test mysqlbinlog --base64-output=DECODE-ROWS -v /var/lib/mysql/mysql-bin.000001
```

You should see SQL statements and row data changes.

## Step 11: Test Interactive Menu

```bash
# Run interactive test menu
./scripts/run_tests.sh
```

Try each menu option:
1. Test basic operations
2. Show binary log information
3. Test transactions
4. Show current table state
5. Create checkpoint
6. Run all tests

## Step 12: Test Point-in-Time Recovery (Advanced)

```bash
# 1. Note current position
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"

# 2. Insert a test record
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "INSERT INTO undo_redo_test.test_table (value) VALUES ('Before Recovery');"

# 3. Note position again
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"

# 4. Insert another record (this we'll undo)
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "INSERT INTO undo_redo_test.test_table (value) VALUES ('To Be Undone');"

# 5. View current state
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table ORDER BY id DESC LIMIT 5;"

# 6. Get the position before the last insert
STOP_POSITION=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SHOW MASTER STATUS;" | awk '{print $2}')
echo "Current position: $STOP_POSITION"

# 7. To recover, you would: backup, restore to specific position
# (This is a demonstration - actual recovery requires proper backup procedures)
```

## Troubleshooting

### Container won't start
```bash
# Check logs
docker-compose logs mysql

# Check if port 3306 is already in use
sudo lsof -i :3306

# Remove and restart
docker-compose down -v
docker-compose up -d
```

### Can't connect to MySQL
```bash
# Wait longer (MySQL takes time to initialize)
sleep 20

# Check if MySQL is ready
docker exec mysql_binlog_test mysqladmin ping -uroot -prootpassword

# Test connection
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT 1;"
```

### Python script fails
```bash
# Install MySQL client if needed (on host)
# Ubuntu/Debian:
sudo apt-get install mysql-client

# Or use Docker exec method:
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "YOUR SQL HERE"
```

### Binlog not showing events
```bash
# Ensure transactions are committed
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "FLUSH LOGS;"

# Check binlog is actually enabled
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT @@log_bin;"
```

## Success Criteria

✅ Container is running
✅ Database `undo_redo_test` exists
✅ Table `test_table` has 2 columns (id, value)
✅ Binary logging is enabled (log_bin = ON)
✅ Binlog format is ROW
✅ Binary log files exist and contain events
✅ Test scripts run successfully
✅ Transactions work (COMMIT/ROLLBACK)
✅ Checkpoints can be created
✅ Binlog events can be viewed

## Quick Verification Script

Run this to verify everything at once:

```bash
echo "=== Verifying MySQL Binlog Test Setup ==="
echo ""
echo "1. Checking container..."
docker ps | grep mysql_binlog_test && echo "✅ Container running" || echo "❌ Container not running"

echo ""
echo "2. Checking MySQL connection..."
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT 1;" &>/dev/null && echo "✅ MySQL accessible" || echo "❌ Cannot connect to MySQL"

echo ""
echo "3. Checking database..."
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "USE undo_redo_test; SELECT COUNT(*) FROM test_table;" &>/dev/null && echo "✅ Database and table exist" || echo "❌ Database/table missing"

echo ""
echo "4. Checking binlog..."
BINLOG_ENABLED=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT @@log_bin;")
[ "$BINLOG_ENABLED" = "1" ] && echo "✅ Binary logging enabled" || echo "❌ Binary logging disabled"

echo ""
echo "5. Checking binlog format..."
BINLOG_FORMAT=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SELECT @@binlog_format;")
[ "$BINLOG_FORMAT" = "ROW" ] && echo "✅ Binlog format is ROW" || echo "⚠️  Binlog format is $BINLOG_FORMAT"

echo ""
echo "6. Checking binlog files..."
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINARY LOGS;" &>/dev/null && echo "✅ Binlog files exist" || echo "❌ No binlog files"

echo ""
echo "=== Verification Complete ==="
```

Copy and run the script above to get a quick status check of your entire setup!
