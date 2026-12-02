CREATE TABLE IF NOT EXISTS Items (
  id INT PRIMARY KEY,
  type VARCHAR(32) NOT NULL,
  on_use INT NOT NULL,
  name VARCHAR(80) NOT NULL
);
CREATE TABLE IF NOT EXISTS I_owned (
  u_id INT NOT NULL,
  i_id INT NOT NULL,
  count INT NOT NULL,
  PRIMARY KEY (u_id, i_id),
  FOREIGN KEY (u_id) REFERENCES Users(id) ON DELETE CASCADE,
  FOREIGN KEY (i_id) REFERENCES Items(id)
);
CREATE TABLE IF NOT EXISTS Characters (
  id INT PRIMARY KEY, name VARCHAR(80), health INT, attack INT, defense INT,
  speed INT, rarity INT, multiplier FLOAT, is_enemy BOOLEAN
);
CREATE TABLE IF NOT EXISTS C_owned (
  u_id INT NOT NULL, c_id INT NOT NULL,
  healthUp INT DEFAULT 0, attackUp INT DEFAULT 0, defenseUp INT DEFAULT 0,
  speedUp INT DEFAULT 0, g_id INT, level INT DEFAULT 1, exp INT DEFAULT 0,
  in_team BOOLEAN DEFAULT FALSE, PRIMARY KEY (u_id, c_id),
  FOREIGN KEY (u_id) REFERENCES Users(id) ON DELETE CASCADE,
  FOREIGN KEY (c_id) REFERENCES Characters(id)
);
INSERT INTO Items (id,type,on_use,name) VALUES
  (1,'item',1,'Tome of Wisdom I'), (2,'item',1,'Tome of Wisdom II'),
  (3,'item',1,'Tome of Wisdom III'), (4,'item',1,'Tome of Wisdom IV'),
  (5,'item',1,'Tome of Wisdom V'), (6,'item',1,'Potion of Wisdom I'),
  (7,'item',1,'Potion of Wisdom II'), (8,'item',1,'Potion of Wisdom III'),
  (9,'item',1,'Potion of Wisdom IV'), (10,'item',1,'Potion of Wisdom V'),
  (11,'item',1,'Health Fruit'), (12,'item',1,'Health Elixir'),
  (13,'item',1,'Attack Fruit'), (14,'item',1,'Attack Elixir'),
  (15,'item',1,'Defense Fruit'), (16,'item',1,'Defense Elixir'),
  (17,'item',1,'Speed Fruit'), (18,'item',1,'Speed Elixir'),
  (19,'coin',50,'Small Coin Purse'), (20,'coin',50,'Medium Coin Purse'),
  (21,'coin',50,'Large Coin Purse'), (22,'coin',50,'Heavy Coin Purse'),
  (23,'coin',50,'Grand Coin Purse')
ON DUPLICATE KEY UPDATE id=Items.id;
