-- TP Cassandra Lab 2 : Shoutter
-- Mohamed-Amine YAHYAOUI

CREATE KEYSPACE IF NOT EXISTS shoutter
  WITH replication = {'class': 'NetworkTopologyStrategy', 'dc1': 3};

USE shoutter;

-- 2.5 Table des comptes
CREATE TABLE users (
  username     text PRIMARY KEY,
  display_name text,
  hero_name    text,
  publisher    text,
  created_at   timestamp
);

-- 4.3 Les trois tables (R1, R2, R3)
-- CREATE TABLE following ( ... );
-- CREATE TABLE followers ( ... );
-- CREATE TABLE shouts_by_user ( ... ) WITH CLUSTERING ORDER BY ( ... );
