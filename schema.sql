-- Create database for undo/redo testing
CREATE DATABASE IF NOT EXISTS undo_redo_test;

USE undo_redo_test;

-- Create a simple table with 2 columns
CREATE TABLE IF NOT EXISTS test_table (
    id INT PRIMARY KEY AUTO_INCREMENT,
    value VARCHAR(255) NOT NULL
) ENGINE=InnoDB;

-- Insert some initial test data
INSERT INTO test_table (value) VALUES
    ('Initial record 1'),
    ('Initial record 2'),
    ('Initial record 3');

-- Show the initial state
SELECT * FROM test_table;
