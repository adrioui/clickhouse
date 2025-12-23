-- Create database on all nodes
CREATE DATABASE IF NOT EXISTS test_db ON CLUSTER 'my_cluster';

-- Create local ReplicatedMergeTree table (on all nodes)
CREATE TABLE IF NOT EXISTS test_db.events_local ON CLUSTER 'my_cluster'
(
    event_id UInt64,
    event_time DateTime,
    user_id UInt32,
    event_type String,
    payload String
)
ENGINE = ReplicatedMergeTree('/clickhouse/tables/{shard}/test_db/events_local', '{replica}')
PARTITION BY toYYYYMM(event_time)
ORDER BY (event_time, event_id);

-- Create Distributed table for querying across all shards
CREATE TABLE IF NOT EXISTS test_db.events ON CLUSTER 'my_cluster'
AS test_db.events_local
ENGINE = Distributed('my_cluster', 'test_db', 'events_local', rand());

-- Insert sample data (will be distributed across shards)
INSERT INTO test_db.events (event_id, event_time, user_id, event_type, payload)
VALUES
    (1, now(), 1001, 'click', '{"page": "home"}'),
    (2, now(), 1002, 'view', '{"page": "product"}'),
    (3, now(), 1003, 'purchase', '{"product_id": 123}'),
    (4, now(), 1001, 'click', '{"page": "checkout"}'),
    (5, now(), 1004, 'view', '{"page": "home"}'),
    (6, now(), 1002, 'click', '{"page": "cart"}');
