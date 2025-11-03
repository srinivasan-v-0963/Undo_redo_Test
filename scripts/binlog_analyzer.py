#!/usr/bin/env python3
"""
Binary Log Analyzer for Undo/Redo Testing
This script helps analyze MySQL binary logs and demonstrates checkpoint operations.
"""

import subprocess
import sys
import argparse
from datetime import datetime


class BinlogAnalyzer:
    def __init__(self, host='localhost', user='root', password='rootpassword', port=3306):
        self.host = host
        self.user = user
        self.password = password
        self.port = port

    def execute_mysql_command(self, command):
        """Execute a MySQL command and return the output"""
        cmd = [
            'mysql',
            f'--host={self.host}',
            f'--user={self.user}',
            f'--password={self.password}',
            f'--port={self.port}',
            '-e', command
        ]

        try:
            result = subprocess.run(cmd, capture_output=True, text=True, check=True)
            return result.stdout
        except subprocess.CalledProcessError as e:
            print(f"Error executing MySQL command: {e}")
            print(f"Error output: {e.stderr}")
            return None

    def show_binary_logs(self):
        """Show all binary log files"""
        print("\n=== Binary Log Files ===")
        output = self.execute_mysql_command("SHOW BINARY LOGS;")
        if output:
            print(output)
        return output

    def show_master_status(self):
        """Show current binary log position"""
        print("\n=== Current Binary Log Position ===")
        output = self.execute_mysql_command("SHOW MASTER STATUS;")
        if output:
            print(output)
        return output

    def show_binlog_events(self, binlog_file, limit=50):
        """Show events from a specific binary log file"""
        print(f"\n=== Binary Log Events from {binlog_file} (limit: {limit}) ===")
        command = f"SHOW BINLOG EVENTS IN '{binlog_file}' LIMIT {limit};"
        output = self.execute_mysql_command(command)
        if output:
            print(output)
        return output

    def create_checkpoint(self, checkpoint_name):
        """Create a checkpoint by flushing logs"""
        print(f"\n=== Creating Checkpoint: {checkpoint_name} ===")
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

        # Insert a marker record
        command = f"""
        USE undo_redo_test;
        INSERT INTO test_table (value)
        VALUES ('CHECKPOINT: {checkpoint_name} at {timestamp}');
        """
        self.execute_mysql_command(command)

        # Flush logs to create a new binlog file
        output = self.execute_mysql_command("FLUSH LOGS;")
        print(f"Checkpoint '{checkpoint_name}' created at {timestamp}")
        self.show_master_status()
        return output

    def show_table_state(self):
        """Show current state of the test table"""
        print("\n=== Current Table State ===")
        output = self.execute_mysql_command("SELECT * FROM undo_redo_test.test_table;")
        if output:
            print(output)
        return output


def main():
    parser = argparse.ArgumentParser(description='MySQL Binary Log Analyzer')
    parser.add_argument('--host', default='localhost', help='MySQL host')
    parser.add_argument('--user', default='root', help='MySQL user')
    parser.add_argument('--password', default='rootpassword', help='MySQL password')
    parser.add_argument('--port', type=int, default=3306, help='MySQL port')
    parser.add_argument('--action',
                       choices=['show-logs', 'show-status', 'show-events', 'checkpoint', 'show-table'],
                       required=True,
                       help='Action to perform')
    parser.add_argument('--binlog-file', help='Binary log file name (for show-events)')
    parser.add_argument('--checkpoint-name', help='Checkpoint name (for checkpoint action)')
    parser.add_argument('--limit', type=int, default=50, help='Limit for show-events')

    args = parser.parse_args()

    analyzer = BinlogAnalyzer(
        host=args.host,
        user=args.user,
        password=args.password,
        port=args.port
    )

    if args.action == 'show-logs':
        analyzer.show_binary_logs()
    elif args.action == 'show-status':
        analyzer.show_master_status()
    elif args.action == 'show-events':
        if not args.binlog_file:
            print("Error: --binlog-file is required for show-events action")
            sys.exit(1)
        analyzer.show_binlog_events(args.binlog_file, args.limit)
    elif args.action == 'checkpoint':
        if not args.checkpoint_name:
            print("Error: --checkpoint-name is required for checkpoint action")
            sys.exit(1)
        analyzer.create_checkpoint(args.checkpoint_name)
    elif args.action == 'show-table':
        analyzer.show_table_state()


if __name__ == '__main__':
    main()
