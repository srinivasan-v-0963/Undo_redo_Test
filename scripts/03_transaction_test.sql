-- Transaction Testing with Checkpoints
-- This demonstrates COMMIT and ROLLBACK operations

USE undo_redo_test;

-- Show current state
SELECT '=== State before transaction ===' AS '';
SELECT * FROM test_table;

-- Transaction 1: COMMIT (will be permanent)
SELECT '=== Transaction 1: Testing COMMIT ===' AS '';
START TRANSACTION;
INSERT INTO test_table (value) VALUES ('Transaction 1 - Will Commit');
SELECT * FROM test_table;
COMMIT;

SELECT '=== After COMMIT ===' AS '';
SELECT * FROM test_table;

-- Transaction 2: ROLLBACK (will be undone)
SELECT '=== Transaction 2: Testing ROLLBACK ===' AS '';
START TRANSACTION;
INSERT INTO test_table (value) VALUES ('Transaction 2 - Will Rollback');
UPDATE test_table SET value = 'Should be rolled back' WHERE id = 1;
SELECT '--- Data during transaction (before rollback) ---' AS '';
SELECT * FROM test_table;
ROLLBACK;

SELECT '=== After ROLLBACK ===' AS '';
SELECT * FROM test_table;

-- Transaction 3: Multiple operations with SAVEPOINT
SELECT '=== Transaction 3: Testing SAVEPOINT ===' AS '';
START TRANSACTION;

INSERT INTO test_table (value) VALUES ('Before Savepoint');
SAVEPOINT sp1;

INSERT INTO test_table (value) VALUES ('After Savepoint - Will be rolled back');
UPDATE test_table SET value = 'Modified after savepoint' WHERE id = 3;
SELECT '--- Data before rollback to savepoint ---' AS '';
SELECT * FROM test_table;

ROLLBACK TO SAVEPOINT sp1;
SELECT '=== After ROLLBACK TO SAVEPOINT ===' AS '';
SELECT * FROM test_table;

COMMIT;
SELECT '=== Final state after partial commit ===' AS '';
SELECT * FROM test_table;
