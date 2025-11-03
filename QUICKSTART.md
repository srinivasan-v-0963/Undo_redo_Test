# Quick Start Guide - 5 Minutes to Verify

This is the fastest way to verify your MySQL binlog test setup works.

## Method 1: Automated Verification (Recommended)

Run the automated verification script:

```bash
./verify.sh
```

This will:
- ✅ Check all prerequisites
- ✅ Start MySQL container
- ✅ Test database and tables
- ✅ Verify binlog is working
- ✅ Run test operations
- ✅ Show summary report

Expected output: **"🎉 All tests passed!"**

## Method 2: Manual 5-Step Verification

### Step 1: Start MySQL (30 seconds)
```bash
docker-compose up -d
sleep 20  # Wait for MySQL to start
```

### Step 2: Verify Connection (5 seconds)
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT 'Connection OK!' AS status;"
```

**Expected:** Shows "Connection OK!"

### Step 3: Check Database & Table (5 seconds)
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
SELECT 'Database:', DATABASE();
SELECT * FROM undo_redo_test.test_table LIMIT 3;
"
```

**Expected:** Shows 3 initial records

### Step 4: Verify Binlog is Enabled (5 seconds)
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
SELECT @@log_bin AS binlog_enabled, @@binlog_format AS format;
SHOW BINARY LOGS;
"
```

**Expected:**
- binlog_enabled: 1
- format: ROW
- At least one binlog file listed

### Step 5: Run Test & Verify It's Captured (30 seconds)
```bash
# Insert a test record
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
INSERT INTO undo_redo_test.test_table (value) VALUES ('Test $(date +%s)');
SELECT * FROM undo_redo_test.test_table ORDER BY id DESC LIMIT 1;
"

# Check it was logged in binlog
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
SHOW MASTER STATUS;
"
```

**Expected:**
- Your test record appears
- Binlog position has increased

## Method 3: One-Line Verification

Run everything at once:

```bash
docker-compose up -d && sleep 20 && docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT @@log_bin, @@binlog_format; SELECT * FROM undo_redo_test.test_table LIMIT 3; SHOW BINARY LOGS;"
```

**Expected output should show:**
- log_bin: 1
- binlog_format: ROW
- 3 initial records
- At least one binlog file

## Quick Tests

### Test INSERT, UPDATE, DELETE
```bash
./scripts/run_tests.sh 1
```

### Test Transactions (COMMIT/ROLLBACK)
```bash
./scripts/run_tests.sh 3
```

### Interactive Menu
```bash
./scripts/run_tests.sh
```

### Create a Checkpoint
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
INSERT INTO undo_redo_test.test_table (value) VALUES ('CHECKPOINT: Manual Test');
FLUSH LOGS;
SHOW BINARY LOGS;
"
```

## Verify Undo/Redo Capability

### Demo: Point-in-Time Recovery Concept

```bash
# 1. Show current state
echo "=== BEFORE ==="
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table;"

# 2. Note current binlog position (this is our "checkpoint")
echo -e "\n=== CHECKPOINT ==="
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"

# 3. Make some changes
echo -e "\n=== MAKING CHANGES ==="
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "
INSERT INTO undo_redo_test.test_table (value) VALUES ('Change 1');
UPDATE undo_redo_test.test_table SET value = 'Modified' WHERE id = 1;
DELETE FROM undo_redo_test.test_table WHERE id = 2;
"

# 4. Show changed state
echo -e "\n=== AFTER CHANGES ==="
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table;"

# 5. Show binlog events (you can see all changes recorded)
echo -e "\n=== BINLOG CAPTURED THESE CHANGES ==="
BINLOG_FILE=$(docker exec mysql_binlog_test mysql -uroot -prootpassword -N -e "SHOW MASTER STATUS;" | awk '{print $1}')
docker exec mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINLOG EVENTS IN '$BINLOG_FILE' LIMIT 20;"

echo -e "\n✅ All changes are recorded in binlog!"
echo "   You could use these binlog events to:"
echo "   - REDO: Replay changes to another database"
echo "   - UNDO: Restore to the checkpoint position"
```

## Troubleshooting

### "Container not found"
```bash
docker-compose up -d
sleep 20
```

### "Cannot connect to MySQL"
```bash
# Wait longer - MySQL takes time to initialize
docker-compose logs -f mysql
# Look for "ready for connections" message
```

### "Error 2003: Can't connect"
```bash
# Check if MySQL is really ready
docker exec mysql_binlog_test mysqladmin ping -uroot -prootpassword

# If still failing, restart:
docker-compose down -v
docker-compose up -d
sleep 30
```

### "Table doesn't exist"
```bash
# Reinitialize the database
docker-compose down -v
docker-compose up -d
sleep 30
docker exec mysql_binlog_test mysql -uroot -prootpassword < schema.sql
```

## Success Indicators

When everything works, you should see:

✅ **Container running:** `docker ps` shows mysql_binlog_test
✅ **MySQL accessible:** Can run queries
✅ **Database exists:** undo_redo_test database present
✅ **Table has 2 columns:** id (INT), value (VARCHAR)
✅ **Binlog enabled:** log_bin = ON
✅ **Binlog format ROW:** binlog_format = ROW
✅ **Binlog files exist:** SHOW BINARY LOGS returns results
✅ **Operations logged:** Changes appear in binlog events

## Next Steps

Once verified, try:

1. **Explore binlog events:**
   ```bash
   docker exec mysql_binlog_test mysqlbinlog --base64-output=DECODE-ROWS -v /var/lib/mysql/mysql-bin.000001 | less
   ```

2. **Run transaction tests:**
   ```bash
   ./scripts/run_tests.sh 3
   ```

3. **Create checkpoints:**
   ```bash
   python3 scripts/binlog_analyzer.py --action checkpoint --checkpoint-name "My_Checkpoint"
   ```

4. **Read full guide:**
   - `VERIFY.md` - Detailed step-by-step verification
   - `README.md` - Complete documentation

## Get Help

If verification fails:
1. Run `./verify.sh` for detailed diagnostics
2. Check `docker-compose logs mysql`
3. See `VERIFY.md` troubleshooting section
