-- LeadFlow Pro - Supabase Schema
-- Run this in Supabase SQL Editor

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- =============================================
-- USERS TABLE (managed by admin)
-- =============================================
CREATE TABLE IF NOT EXISTS lf_users (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  username TEXT UNIQUE NOT NULL,
  team TEXT NOT NULL CHECK (team IN ('admin','campaign','database','scrub','tv','qc','delivery','wfm')),
  password_hash TEXT NOT NULL DEFAULT 'default_12341234',
  password_changed BOOLEAN DEFAULT FALSE,
  allowed_ips TEXT[] DEFAULT '{}',
  last_login TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- PROJECTS TABLE (created by Campaign Team)
-- =============================================
CREATE TABLE IF NOT EXISTS lf_projects (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  client_name TEXT NOT NULL,
  project_name TEXT NOT NULL,
  cid TEXT UNIQUE NOT NULL,
  did TEXT UNIQUE NOT NULL,
  scope TEXT,
  project_type TEXT NOT NULL CHECK (project_type IN ('voice','non-voice','appt','blended')),
  target INTEGER NOT NULL DEFAULT 0,
  cpl NUMERIC(10,2) NOT NULL DEFAULT 0,
  discount NUMERIC(5,2) NOT NULL DEFAULT 0,
  revenue NUMERIC(14,2) GENERATED ALWAYS AS (target * cpl * (100 - discount) / 100) STORED,
  created_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- DATABASE ENTRIES
-- =============================================
CREATE TABLE IF NOT EXISTS lf_database_entries (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  project_id UUID REFERENCES lf_projects(id) ON DELETE CASCADE,
  batch1 INTEGER DEFAULT 0,
  batch2 INTEGER DEFAULT 0,
  batch3 INTEGER DEFAULT 0,
  batch4 INTEGER DEFAULT 0,
  batch5 INTEGER DEFAULT 0,
  total_batches INTEGER GENERATED ALWAYS AS (batch1 + batch2 + batch3 + batch4 + batch5) STORED,
  source TEXT,
  comments TEXT,
  created_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- SCRUBBING ENTRIES
-- =============================================
CREATE TABLE IF NOT EXISTS lf_scrubbing_entries (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  project_id UUID REFERENCES lf_projects(id) ON DELETE CASCADE,
  total_received INTEGER DEFAULT 0,
  accepted INTEGER DEFAULT 0,
  rejected INTEGER DEFAULT 0,
  rejection_rate NUMERIC(5,2) GENERATED ALWAYS AS (
    CASE WHEN total_received > 0 THEN ROUND((rejected::NUMERIC / total_received) * 100, 2) ELSE 0 END
  ) STORED,
  qualification_status TEXT CHECK (qualification_status IN ('Accepted','Rejected')),
  comments TEXT,
  created_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- TV (TELE-VERIFICATION) ENTRIES
-- =============================================
CREATE TABLE IF NOT EXISTS lf_tv_entries (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  project_id UUID REFERENCES lf_projects(id) ON DELETE CASCADE,
  total_called INTEGER DEFAULT 0,
  verified_count INTEGER DEFAULT 0,
  disposition TEXT CHECK (disposition IN ('Interested','Not Interested','Callback','No Response','Invalid Number')),
  comments TEXT,
  created_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- QC ENTRIES
-- =============================================
CREATE TABLE IF NOT EXISTS lf_qc_entries (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  project_id UUID REFERENCES lf_projects(id) ON DELETE CASCADE,
  email_received TIMESTAMPTZ,
  qc_status TEXT CHECK (qc_status IN ('Pending','WIP','Completed')) DEFAULT 'Pending',
  priority TEXT CHECK (priority IN ('High','Medium','Low')) DEFAULT 'Medium',
  accepted_count INTEGER DEFAULT 0,
  rejected_count INTEGER DEFAULT 0,
  total_count INTEGER GENERATED ALWAYS AS (accepted_count + rejected_count) STORED,
  comments TEXT,
  email_sent TIMESTAMPTZ,
  created_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- DELIVERY ENTRIES
-- =============================================
CREATE TABLE IF NOT EXISTS lf_delivery_entries (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  project_id UUID REFERENCES lf_projects(id) ON DELETE CASCADE,
  final_delivered INTEGER DEFAULT 0,
  rejected_leads INTEGER DEFAULT 0,
  rejection_percent NUMERIC(5,2) GENERATED ALWAYS AS (
    CASE WHEN (final_delivered + rejected_leads) > 0
    THEN ROUND((rejected_leads::NUMERIC / (final_delivered + rejected_leads)) * 100, 2)
    ELSE 0 END
  ) STORED,
  comments TEXT,
  created_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- AUDIT LOGS
-- =============================================
CREATE TABLE IF NOT EXISTS lf_audit_logs (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  team TEXT NOT NULL,
  username TEXT,
  action TEXT NOT NULL,
  entity_type TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================
-- COUNTERS (for DID/CID auto-increment)
-- =============================================
CREATE TABLE IF NOT EXISTS lf_counters (
  name TEXT PRIMARY KEY,
  value INTEGER NOT NULL DEFAULT 0
);
INSERT INTO lf_counters (name, value) VALUES ('did', 25000), ('cid', 1000)
ON CONFLICT (name) DO NOTHING;

-- =============================================
-- DEFAULT ADMIN USER
-- =============================================
INSERT INTO lf_users (username, team, password_hash, password_changed)
VALUES 
  ('admin', 'admin', '12341234', false),
  ('campaign', 'campaign', '12341234', false),
  ('database', 'database', '12341234', false),
  ('scrub', 'scrub', '12341234', false),
  ('tv', 'tv', '12341234', false),
  ('qc', 'qc', '12341234', false),
  ('delivery', 'delivery', '12341234', false),
  ('wfm', 'wfm', '12341234', false)
ON CONFLICT (username) DO NOTHING;

-- =============================================
-- ROW LEVEL SECURITY (optional - for extra security)
-- =============================================
-- Disable RLS for simplicity (use API key security instead)
ALTER TABLE lf_users DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_projects DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_database_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_scrubbing_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_tv_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_qc_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_delivery_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_delivery_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_audit_logs DISABLE ROW LEVEL SECURITY;
ALTER TABLE lf_counters DISABLE ROW LEVEL SECURITY;

-- =============================================
-- INDEXES for performance
-- =============================================
CREATE INDEX IF NOT EXISTS idx_projects_client ON lf_projects(client_name);
CREATE INDEX IF NOT EXISTS idx_projects_cid ON lf_projects(cid);
CREATE INDEX IF NOT EXISTS idx_projects_did ON lf_projects(did);
CREATE INDEX IF NOT EXISTS idx_db_entries_project ON lf_database_entries(project_id);
CREATE INDEX IF NOT EXISTS idx_scrub_entries_project ON lf_scrubbing_entries(project_id);
CREATE INDEX IF NOT EXISTS idx_tv_entries_project ON lf_tv_entries(project_id);
CREATE INDEX IF NOT EXISTS idx_qc_entries_project ON lf_qc_entries(project_id);
CREATE INDEX IF NOT EXISTS idx_delivery_entries_project ON lf_delivery_entries(project_id);
CREATE INDEX IF NOT EXISTS idx_audit_logs_team ON lf_audit_logs(team);
CREATE INDEX IF NOT EXISTS idx_audit_logs_created ON lf_audit_logs(created_at DESC);
