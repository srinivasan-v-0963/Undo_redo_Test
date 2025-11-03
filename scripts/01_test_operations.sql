-- Test Operations Script for Undo/Redo Testing
-- This script demonstrates various operations that can be tracked via binlog

USE undo_redo_test;

-- Show current state
SELECT '=== Initial State ===' AS '';
SELECT * FROM test_table;

-- Checkpoint 1: Before INSERT operations
SELECT '=== Checkpoint 1: Performing INSERT operations ===' AS '';
INSERT INTO test_table (value) VALUES ('Test Insert 1');
INSERT INTO test_table (value) VALUES ('Test Insert 2');
SELECT * FROM test_table;

-- Checkpoint 2: Before UPDATE operations
SELECT '=== Checkpoint 2: Performing UPDATE operations ===' AS '';
UPDATE test_table SET value = 'Updated Record' WHERE id = 1;
SELECT * FROM test_table;

-- Checkpoint 3: Before DELETE operations
SELECT '=== Checkpoint 3: Performing DELETE operations ===' AS '';
DELETE FROM test_table WHERE id = 2;
SELECT * FROM test_table;

-- Show final state
SELECT '=== Final State ===' AS '';
SELECT * FROM test_table;
