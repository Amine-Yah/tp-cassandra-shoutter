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
CREATE TABLE following (
  username text,
  followed text,
  PRIMARY KEY ((username), followed)
);

CREATE TABLE followers (
  username text,
  follower text,
  PRIMARY KEY ((username), follower)
);

CREATE TABLE shouts_by_user (
  username text,
  month    text,
  shout_id timeuuid,
  body     text,
  PRIMARY KEY ((username, month), shout_id)
) WITH CLUSTERING ORDER BY (shout_id DESC);

-- 6.1 Index SAI pour chercher par éditeur
CREATE INDEX users_publisher_idx ON users (publisher) USING 'sai';
