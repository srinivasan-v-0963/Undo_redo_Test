-- Script to show binary log information
-- This helps identify checkpoints and track changes

-- Show current binlog files
SHOW BINARY LOGS;

-- Show current binlog position
SHOW MASTER STATUS;

-- Show binlog events (use the binlog filename from SHOW BINARY LOGS)
-- Example: SHOW BINLOG EVENTS IN 'mysql-bin.000001';
-- Uncomment and modify the following line with your actual binlog filename:
-- SHOW BINLOG EVENTS IN 'mysql-bin.000001' LIMIT 100;
