#!/usr/bin/env python3
"""
Database migration script to add Secret Sharing columns to encrypted_entries table.
Run this script to update your existing database with the new columns.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from sqlalchemy import create_engine, text, inspect
from config import DATABASE_URL
import logging

# Set up logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

def check_column_exists(engine, table_name, column_name):
    """Check if a column exists in a table."""
    inspector = inspect(engine)
    columns = [col['name'] for col in inspector.get_columns(table_name)]
    return column_name in columns

def migrate_secret_sharing_columns():
    """Add secret sharing columns to encrypted_entries table."""
    
    logger.info("🔄 Starting Secret Sharing database migration...")
    
    # Create engine
    engine = create_engine(DATABASE_URL)
    
    # Define the columns to add
    columns_to_add = [
        ("uses_secret_sharing", "BOOLEAN DEFAULT FALSE"),
        ("sharing_threshold", "INTEGER"),
        ("sharing_total", "INTEGER"),
        ("sharing_metadata", "TEXT")
    ]
    
    try:
        with engine.begin() as conn:
            # Check if table exists
            inspector = inspect(engine)
            if 'encrypted_entries' not in inspector.get_table_names():
                logger.error("❌ Table 'encrypted_entries' does not exist!")
                logger.info("💡 Please run the main application first to create the base tables.")
                return False
            
            # Check and add each column
            for column_name, column_definition in columns_to_add:
                if check_column_exists(engine, 'encrypted_entries', column_name):
                    logger.info(f"✅ Column '{column_name}' already exists, skipping...")
                else:
                    logger.info(f"➕ Adding column '{column_name}'...")
                    
                    if engine.dialect.name == 'postgresql':
                        # PostgreSQL syntax
                        sql = f"ALTER TABLE encrypted_entries ADD COLUMN {column_name} {column_definition}"
                    elif engine.dialect.name == 'sqlite':
                        # SQLite syntax
                        sql = f"ALTER TABLE encrypted_entries ADD COLUMN {column_name} {column_definition}"
                    else:
                        # Generic SQL
                        sql = f"ALTER TABLE encrypted_entries ADD COLUMN {column_name} {column_definition}"
                    
                    conn.execute(text(sql))
                    logger.info(f"✅ Successfully added column '{column_name}'")
            
            logger.info("🎉 Secret Sharing migration completed successfully!")
            return True
            
    except Exception as e:
        logger.error(f"❌ Migration failed: {str(e)}")
        logger.error("💡 This might be because:")
        logger.error("   - The database is not accessible")
        logger.error("   - The table structure has changed")
        logger.error("   - There are permission issues")
        return False

def verify_migration():
    """Verify that all secret sharing columns exist."""
    
    logger.info("🔍 Verifying migration...")
    
    engine = create_engine(DATABASE_URL)
    
    required_columns = [
        "uses_secret_sharing",
        "sharing_threshold", 
        "sharing_total",
        "sharing_metadata"
    ]
    
    try:
        inspector = inspect(engine)
        existing_columns = [col['name'] for col in inspector.get_columns('encrypted_entries')]
        
        missing_columns = []
        for column in required_columns:
            if column in existing_columns:
                logger.info(f"✅ Column '{column}' exists")
            else:
                logger.error(f"❌ Column '{column}' missing")
                missing_columns.append(column)
        
        if missing_columns:
            logger.error(f"❌ Migration incomplete. Missing columns: {missing_columns}")
            return False
        else:
            logger.info("🎉 All secret sharing columns are present!")
            return True
            
    except Exception as e:
        logger.error(f"❌ Verification failed: {str(e)}")
        return False

def show_table_schema():
    """Show the current table schema for debugging."""
    
    logger.info("📋 Current encrypted_entries table schema:")
    
    engine = create_engine(DATABASE_URL)
    
    try:
        inspector = inspect(engine)
        columns = inspector.get_columns('encrypted_entries')
        
        print("\n" + "="*60)
        print("ENCRYPTED_ENTRIES TABLE SCHEMA")
        print("="*60)
        
        for i, col in enumerate(columns, 1):
            nullable = "NULL" if col['nullable'] else "NOT NULL"
            default = f" DEFAULT {col['default']}" if col['default'] is not None else ""
            print(f"{i:2d}. {col['name']:<20} {str(col['type']):<15} {nullable}{default}")
        
        print("="*60)
        print(f"Total columns: {len(columns)}")
        print()
        
    except Exception as e:
        logger.error(f"❌ Could not show schema: {str(e)}")

def main():
    """Main migration function."""
    
    print("🔐 QVault Secret Sharing Database Migration")
    print("=" * 50)
    
    # Show current schema
    show_table_schema()
    
    # Run migration
    success = migrate_secret_sharing_columns()
    
    if success:
        # Verify migration
        verify_migration()
        print("\n✅ Migration completed successfully!")
        print("🚀 You can now use the Secret Sharing functionality!")
    else:
        print("\n❌ Migration failed!")
        print("💡 Please check the error messages above and try again.")
        return 1
    
    return 0

if __name__ == "__main__":
    exit_code = main()
    sys.exit(exit_code)