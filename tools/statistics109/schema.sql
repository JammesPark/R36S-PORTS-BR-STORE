-- Apply only to the new ratings database, never the download database.
CREATE TABLE IF NOT EXISTS votes (
 installation TEXT NOT NULL, port_id TEXT NOT NULL,
 seq INTEGER NOT NULL CHECK(seq>0), value INTEGER NOT NULL CHECK(value IN (-1,0,1)),
 PRIMARY KEY(installation,port_id)
);
CREATE INDEX IF NOT EXISTS votes_port ON votes(port_id,value);

-- Separate scheme: binary votes are retained unmodified.
CREATE TABLE IF NOT EXISTS star_votes (
 installation TEXT NOT NULL, port_id TEXT NOT NULL,
 seq INTEGER NOT NULL CHECK(seq>0), value INTEGER NOT NULL CHECK(typeof(value)='integer' AND value BETWEEN 0 AND 5),
 PRIMARY KEY(installation,port_id)
);
CREATE INDEX IF NOT EXISTS star_votes_port ON star_votes(port_id,value);
