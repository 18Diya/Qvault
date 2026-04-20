-- Add Secret Sharing columns to encrypted_entries table
-- Run this SQL script against your PostgreSQL database

-- Add uses_secret_sharing column
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name='encrypted_entries' AND column_name='uses_secret_sharing'
    ) THEN
        ALTER TABLE encrypted_entries ADD COLUMN uses_secret_sharing BOOLEAN DEFAULT FALSE;
        RAISE NOTICE 'Added column uses_secret_sharing';
    ELSE
        RAISE NOTICE 'Column uses_secret_sharing already exists';
    END IF;
END $$;

-- Add sharing_threshold column
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name='encrypted_entries' AND column_name='sharing_threshold'
    ) THEN
        ALTER TABLE encrypted_entries ADD COLUMN sharing_threshold INTEGER;
        RAISE NOTICE 'Added column sharing_threshold';
    ELSE
        RAISE NOTICE 'Column sharing_threshold already exists';
    END IF;
END $$;

-- Add sharing_total column
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name='encrypted_entries' AND column_name='sharing_total'
    ) THEN
        ALTER TABLE encrypted_entries ADD COLUMN sharing_total INTEGER;
        RAISE NOTICE 'Added column sharing_total';
    ELSE
        RAISE NOTICE 'Column sharing_total already exists';
    END IF;
END $$;

-- Add sharing_metadata column
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name='encrypted_entries' AND column_name='sharing_metadata'
    ) THEN
        ALTER TABLE encrypted_entries ADD COLUMN sharing_metadata TEXT;
        RAISE NOTICE 'Added column sharing_metadata';
    ELSE
        RAISE NOTICE 'Column sharing_metadata already exists';
    END IF;
END $$;

-- Verify the columns were added
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns
WHERE table_name = 'encrypted_entries'
ORDER BY ordinal_position;