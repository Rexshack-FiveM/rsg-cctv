CREATE TABLE IF NOT EXISTS rsg_cctv_cameras (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    site VARCHAR(40) NOT NULL,
    name VARCHAR(30) NOT NULL,
    world INT NOT NULL DEFAULT 0,
    x FLOAT NOT NULL,
    y FLOAT NOT NULL,
    z FLOAT NOT NULL,
    pitch FLOAT NOT NULL,
    yaw FLOAT NOT NULL,
    turn FLOAT NOT NULL,
    broken TINYINT NOT NULL DEFAULT 0,
    created INT NOT NULL,
    KEY site (site)
);

CREATE TABLE IF NOT EXISTS rsg_cctv_sites (
    site VARCHAR(40) NOT NULL PRIMARY KEY,
    owner VARCHAR(12) NOT NULL DEFAULT '',
    label VARCHAR(80) NOT NULL DEFAULT '',
    share TINYINT NOT NULL DEFAULT 0,
    warrant INT NOT NULL DEFAULT 0,
    warrant_by VARCHAR(60) NOT NULL DEFAULT '',
    warrant_why VARCHAR(120) NOT NULL DEFAULT '',
    box VARCHAR(80) NOT NULL DEFAULT ''
);

CREATE TABLE IF NOT EXISTS rsg_cctv_access (
    site VARCHAR(40) NOT NULL,
    citizenid VARCHAR(12) NOT NULL,
    name VARCHAR(60) NOT NULL,
    PRIMARY KEY (site, citizenid)
);

CREATE TABLE IF NOT EXISTS rsg_cctv_evidence (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    site VARCHAR(40) NOT NULL,
    label VARCHAR(80) NOT NULL,
    created INT NOT NULL,
    name VARCHAR(60) NULL,
    plate VARCHAR(12) NULL,
    data TEXT NOT NULL,
    KEY site_created (site, created),
    KEY created (created)
);
