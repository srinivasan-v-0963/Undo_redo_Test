# Step-by-Step Execution Guide

Run these commands one by one on your machine. Each step shows the command, expected output, and what it verifies.

---

## ✅ STEP 1: Check Docker Installation

**Command:**
```bash
docker --version
```

**Expected Output:**
```
Docker version 20.10.x (or higher)
```

**What this verifies:** Docker is installed and accessible

---

## ✅ STEP 2: Check Docker Compose

**Command:**
```bash
docker-compose --version
```

**Expected Output:**
```
docker-compose version 1.29.x (or higher)
```

**What this verifies:** Docker Compose is available

---

## ✅ STEP 3: Start MySQL Container

**Command:**
```bash
docker-compose up -d
```

**Expected Output:**
```
Creating network "undo_redo_test_default" with the default driver
Creating volume "undo_redo_test_mysql_data" with local driver
Creating mysql_binlog_test ... done
```

**What this verifies:** Container can be created and started

---

## ✅ STEP 4: Check Container is Running

**Command:**
```bash
docker ps | grep mysql_binlog_test
```

**Expected Output:**
```
CONTAINER ID   IMAGE        COMMAND                  CREATED          STATUS                    PORTS                               NAMES
xxxxxxxxxxxxx  mysql:8.0    "docker-entrypoint.s…"   X seconds ago    Up X seconds (healthy)    0.0.0.0:3306->3306/tcp, 33060/tcp   mysql_binlog_test
```

**What this verifies:** Container is up and running

---

## ✅ STEP 5: Wait for MySQL to Be Ready

**Command:**
```bash
# Watch logs for "ready for connections"
docker-compose logs -f mysql
```

**Expected Output (look for these lines):**
```
mysql_binlog_test | [Server] /usr/sbin/mysqld: ready for connections.
mysql_binlog_test | [Server] Version: '8.0.xx'  socket: '/var/run/mysqld/mysqld.sock'  port: 3306
```

**Press Ctrl+C when you see "ready for connections"**

**Alternative command to check:**
```bash
docker exec mysql_binlog_test mysqladmin ping -uroot -prootpassword
```

**Expected:** `mysqld is alive`

**What this verifies:** MySQL has fully started and is accepting connections

---

## ✅ STEP 6: List All Databases

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW DATABASES;"
```

**Expected Output:**
```
+--------------------+
| Database           |
+--------------------+
| information_schema |
| mysql              |
| performance_schema |
| sys                |
| undo_redo_test     |  ← This is our database!
+--------------------+
```

**What this verifies:** Our database `undo_redo_test` was created successfully

---

## ✅ STEP 7: Check Tables in Our Database

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "USE undo_redo_test; SHOW TABLES;"
```

**Expected Output:**
```
+--------------------------+
| Tables_in_undo_redo_test |
+--------------------------+
| test_table               |  ← Our table exists!
+--------------------------+
```

**What this verifies:** Our table was created

---

## ✅ STEP 8: Check Table Structure (2 columns)

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "DESCRIBE undo_redo_test.test_table;"
```

**Expected Output:**
```
+-------+--------------+------+-----+---------+----------------+
| Field | Type         | Null | Key | Default | Extra          |
+-------+--------------+------+-----+---------+----------------+
| id    | int          | NO   | PRI | NULL    | auto_increment |
| value | varchar(255) | NO   |     | NULL    |                |
+-------+--------------+------+-----+---------+----------------+
2 rows in set
```

**What this verifies:** Table has exactly 2 columns (id and value) as required

---

## ✅ STEP 9: Check Initial Data

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SELECT * FROM undo_redo_test.test_table;"
```

**Expected Output:**
```
+----+-------------------+
| id | value             |
+----+-------------------+
|  1 | Initial record 1  |
|  2 | Initial record 2  |
|  3 | Initial record 3  |
+----+-------------------+
3 rows in set
```

**What this verifies:** Initial data was loaded from schema.sql

---

## ✅ STEP 10: Verify Binary Logging is Enabled

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW VARIABLES LIKE 'log_bin';"
```

**Expected Output:**
```
+---------------+-------+
| Variable_name | Value |
+---------------+-------+
| log_bin       | ON    |  ← Must be ON!
+---------------+-------+
```

**What this verifies:** Binary logging is enabled

---

## ✅ STEP 11: Check Binlog Format

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW VARIABLES LIKE 'binlog_format';"
```

**Expected Output:**
```
+---------------+-------+
| Variable_name | Value |
+---------------+-------+
| binlog_format | ROW   |  ← Must be ROW for undo/redo!
+---------------+-------+
```

**What this verifies:** Binlog is using ROW format (logs actual row changes)

---

## ✅ STEP 12: Check Binlog Row Image

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW VARIABLES LIKE 'binlog_row_image';"
```

**Expected Output:**
```
+------------------+-------+
| Variable_name    | Value |
+------------------+-------+
| binlog_row_image | FULL  |  ← Must be FULL for complete undo/redo!
+------------------+-------+
```

**What this verifies:** Complete before/after images are logged

---

## ✅ STEP 13: List Binary Log Files

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINARY LOGS;"
```

**Expected Output:**
```
+------------------+-----------+-----------+
| Log_name         | File_size | Encrypted |
+------------------+-----------+-----------+
| mysql-bin.000001 |       XXX | No        |
+------------------+-----------+-----------+
1 row in set
```

**What this verifies:** At least one binlog file exists

---

## ✅ STEP 14: Show Current Binlog Position

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"
```

**Expected Output:**
```
+------------------+----------+--------------+------------------+-------------------+
| File             | Position | Binlog_Do_DB | Binlog_Ignore_DB | Executed_Gtid_Set |
+------------------+----------+--------------+------------------+-------------------+
| mysql-bin.000001 |      XXX |              |                  |                   |
+------------------+----------+--------------+------------------+-------------------+
```

**Note the Position number - we'll verify it changes after operations**

**What this verifies:** Binlog is actively tracking position

---

## ✅ STEP 15: Test INSERT Operation

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
INSERT INTO undo_redo_test.test_table (value) VALUES ('Test Insert at $(date +%H:%M:%S)');
SELECT * FROM undo_redo_test.test_table ORDER BY id DESC LIMIT 1;
"
```

**Expected Output:**
```
+----+---------------------------+
| id | value                     |
+----+---------------------------+
|  4 | Test Insert at HH:MM:SS   |  ← New record!
+----+---------------------------+
```

**What this verifies:** INSERT operations work

---

## ✅ STEP 16: Verify Binlog Position Changed

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW MASTER STATUS;"
```

**Expected Output:**
```
+------------------+----------+--------------+------------------+-------------------+
| File             | Position | Binlog_Do_DB | Binlog_Ignore_DB | Executed_Gtid_Set |
+------------------+----------+--------------+------------------+-------------------+
| mysql-bin.000001 |      YYY |              |                  |                   |  ← Position increased!
+------------------+----------+--------------+------------------+-------------------+
```

**The Position should be HIGHER than before!**

**What this verifies:** Binlog is capturing our changes

---

## ✅ STEP 17: Test UPDATE Operation

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
UPDATE undo_redo_test.test_table SET value = 'Updated at $(date +%H:%M:%S)' WHERE id = 1;
SELECT * FROM undo_redo_test.test_table WHERE id = 1;
"
```

**Expected Output:**
```
+----+---------------------------+
| id | value                     |
+----+---------------------------+
|  1 | Updated at HH:MM:SS       |  ← Value changed!
+----+---------------------------+
```

**What this verifies:** UPDATE operations work

---

## ✅ STEP 18: Test DELETE Operation

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
DELETE FROM undo_redo_test.test_table WHERE id = 2;
SELECT COUNT(*) as remaining_records FROM undo_redo_test.test_table;
"
```

**Expected Output:**
```
+-------------------+
| remaining_records |
+-------------------+
|                 3 |  ← One less than before (was 4)
+-------------------+
```

**What this verifies:** DELETE operations work

---

## ✅ STEP 19: View Binlog Events

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "SHOW BINLOG EVENTS IN 'mysql-bin.000001' LIMIT 30;"
```

**Expected Output (abbreviated):**
```
+------------------+-----+----------------+-----------+-------------+---------------------------------------+
| Log_name         | Pos | Event_type     | Server_id | End_log_pos | Info                                  |
+------------------+-----+----------------+-----------+-------------+---------------------------------------+
| mysql-bin.000001 |   4 | Format_desc    |         1 |         126 | Server ver: 8.0.xx, Binlog ver: 4     |
| mysql-bin.000001 | 126 | Previous_gtids |         1 |         157 |                                       |
| mysql-bin.000001 | XXX | Query          |         1 |         XXX | BEGIN                                 |
| mysql-bin.000001 | XXX | Table_map      |         1 |         XXX | table_id: XX (undo_redo_test.test_...) |
| mysql-bin.000001 | XXX | Write_rows     |         1 |         XXX | table_id: XX flags: STMT_END_F        |  ← INSERT
| mysql-bin.000001 | XXX | Xid            |         1 |         XXX | COMMIT /* xid=XX */                   |
| mysql-bin.000001 | XXX | Query          |         1 |         XXX | BEGIN                                 |
| mysql-bin.000001 | XXX | Table_map      |         1 |         XXX | table_id: XX (undo_redo_test.test_...) |
| mysql-bin.000001 | XXX | Update_rows    |         1 |         XXX | table_id: XX flags: STMT_END_F        |  ← UPDATE
| mysql-bin.000001 | XXX | Xid            |         1 |         XXX | COMMIT /* xid=XX */                   |
| mysql-bin.000001 | XXX | Query          |         1 |         XXX | BEGIN                                 |
| mysql-bin.000001 | XXX | Table_map      |         1 |         XXX | table_id: XX (undo_redo_test.test_...) |
| mysql-bin.000001 | XXX | Delete_rows    |         1 |         XXX | table_id: XX flags: STMT_END_F        |  ← DELETE
| mysql-bin.000001 | XXX | Xid            |         1 |         XXX | COMMIT /* xid=XX */                   |
+------------------+-----+----------------+-----------+-------------+---------------------------------------+
```

**Look for:** Write_rows (INSERT), Update_rows (UPDATE), Delete_rows (DELETE)

**What this verifies:** All our operations were captured in the binlog!

---

## ✅ STEP 20: Test COMMIT Transaction

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
START TRANSACTION;
INSERT INTO undo_redo_test.test_table (value) VALUES ('Transaction Test - Will Commit');
COMMIT;
SELECT * FROM undo_redo_test.test_table WHERE value LIKE 'Transaction Test%';
"
```

**Expected Output:**
```
+----+----------------------------------+
| id | value                            |
+----+----------------------------------+
|  X | Transaction Test - Will Commit   |  ← Record exists!
+----+----------------------------------+
```

**What this verifies:** COMMIT makes changes permanent

---

## ✅ STEP 21: Test ROLLBACK Transaction

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
START TRANSACTION;
INSERT INTO undo_redo_test.test_table (value) VALUES ('Should Be Rolled Back');
ROLLBACK;
SELECT * FROM undo_redo_test.test_table WHERE value = 'Should Be Rolled Back';
"
```

**Expected Output:**
```
Empty set (0.00 sec)  ← No records! ROLLBACK worked!
```

**What this verifies:** ROLLBACK undoes uncommitted changes

---

## ✅ STEP 22: Create a Checkpoint (Flush Logs)

**Command:**
```bash
docker exec -it mysql_binlog_test mysql -uroot -prootpassword -e "
INSERT INTO undo_redo_test.test_table (value) VALUES ('CHECKPOINT: Manual Test');
FLUSH LOGS;
SHOW BINARY LOGS;
"
```

**Expected Output:**
```
+------------------+-----------+-----------+
| Log_name         | File_size | Encrypted |
+------------------+-----------+-----------+
| mysql-bin.000001 |      XXXX | No        |
| mysql-bin.000002 |       XXX | No        |  ← New binlog file created!
+------------------+-----------+-----------+
```

**What this verifies:** Checkpoints can be created by flushing logs

---

## ✅ STEP 23: View Binlog in Human-Readable Format

**Command:**
```bash
docker exec mysql_binlog_test mysqlbinlog --base64-output=DECODE-ROWS -v /var/lib/mysql/mysql-bin.000001 | head -100
```

**Expected Output:**
```
# You should see SQL-like statements showing:
# - INSERT statements
# - UPDATE statements with before/after values
# - DELETE statements with deleted row data
# - Transaction boundaries (BEGIN, COMMIT)
```

**What this verifies:** Binlog can be decoded to human-readable format

---

## ✅ STEP 24: Run Automated Test Script

**Command:**
```bash
./scripts/run_tests.sh 1
```

**Expected Output:**
```
=== Initial State ===
(Shows 3-4 records)

=== Checkpoint 1: Performing INSERT operations ===
(Shows records after INSERT)

=== Checkpoint 2: Performing UPDATE operations ===
(Shows records after UPDATE)

=== Checkpoint 3: Performing DELETE operations ===
(Shows records after DELETE)
```

**What this verifies:** Test scripts work correctly

---

## ✅ STEP 25: Run Transaction Test

**Command:**
```bash
./scripts/run_tests.sh 3
```

**Expected Output:**
```
=== State before transaction ===
(Shows current records)

=== Transaction 1: Testing COMMIT ===
(Record added and persists)

=== Transaction 2: Testing ROLLBACK ===
(Record disappears after rollback)

=== Transaction 3: Testing SAVEPOINT ===
(Partial rollback works)
```

**What this verifies:** Transaction handling works correctly

---

## ✅ STEP 26: Run Automated Verification

**Command:**
```bash
./verify.sh
```

**Expected Output:**
```
========================================
MySQL Binlog Test Setup - Verification
========================================

[TEST] Checking Docker installation...
✅ PASS: Docker is installed (Docker version XX.XX.X)
✅ PASS: Docker Compose is installed (docker-compose version X.XX.X)

[TEST] Starting MySQL container...
✅ PASS: Container is running

[TEST] Waiting for MySQL to be ready...
✅ PASS: MySQL is ready (took ~Xs)

[TEST] Checking database 'undo_redo_test'...
✅ PASS: Database 'undo_redo_test' exists

... (more tests) ...

========================================
Verification Summary
========================================
Passed: 14
Failed: 0
Total:  14

🎉 All tests passed! Your setup is working correctly.
```

**What this verifies:** Complete end-to-end verification

---

## ✅ STEP 27: Use Python Binlog Analyzer

**Command:**
```bash
python3 scripts/binlog_analyzer.py --action show-logs
```

**Expected Output:**
```
=== Binary Log Files ===
+------------------+-----------+-----------+
| Log_name         | File_size | Encrypted |
+------------------+-----------+-----------+
| mysql-bin.000001 |      XXXX | No        |
| mysql-bin.000002 |       XXX | No        |
+------------------+-----------+-----------+
```

**Command:**
```bash
python3 scripts/binlog_analyzer.py --action show-table
```

**Expected Output:**
```
=== Current Table State ===
+----+----------------------------+
| id | value                      |
+----+----------------------------+
| ... various records ...        |
+----+----------------------------+
```

**What this verifies:** Python analysis tool works

---

## 🎉 SUCCESS CRITERIA

If all steps above work, you have successfully:

✅ **MySQL 8 container running**
✅ **Database created** (undo_redo_test)
✅ **Table with 2 columns** (id, value)
✅ **Binary logging enabled** (log_bin = ON)
✅ **ROW format binlog** (binlog_format = ROW)
✅ **FULL row images** (binlog_row_image = FULL)
✅ **Binlog files exist and are readable**
✅ **INSERT/UPDATE/DELETE captured in binlog**
✅ **Transactions work** (COMMIT/ROLLBACK)
✅ **Checkpoints work** (FLUSH LOGS)
✅ **Test scripts function properly**
✅ **Binlog can be analyzed**

## 📊 Summary

Your MySQL binlog test database is fully functional and ready for undo/redo testing!

You can now:
- Track all database changes via binlog
- Create checkpoints with FLUSH LOGS
- Replay changes (redo) using mysqlbinlog
- Restore to specific positions (undo)
- Test transaction behavior
- Analyze binlog events

## 🔧 Cleanup (when done testing)

**Stop container:**
```bash
docker-compose down
```

**Remove all data (fresh start):**
```bash
docker-compose down -v
```

**Restart fresh:**
```bash
docker-compose down -v && docker-compose up -d
```
