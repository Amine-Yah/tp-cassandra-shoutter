# TP Cassandra Lab 2 : Shoutter

Mohamed-Amine YAHYAOUI

## II Prise en main

### Question 1

'dc1': 3 veut dire que chaque ligne est copiée 3 fois dans le datacenter dc1. C'est le facteur de réplication.
Notre cluster a seulement 3 nœuds, donc chaque nœud garde une copie de tout. Le compte batman est sur cass1, cass2 et cass3.
On le voit avec nodetool status shoutter : chaque nœud possède 100 % des données.

![Question 1 : nodetool status shoutter](captures/02-nodetool-status.png)

Étape 2.5 :

![Étape 2.5 : DESCRIBE TABLE users](captures/02-describe-users.png)

Étape 2.6 :

![Étape 2.6 : COPY users](captures/02-copy-users.png)

### Question 2

Requêtes de l'étape 2.7 :

SELECT token(username), username, display_name, publisher FROM users LIMIT 10;

SELECT * FROM users WHERE username = 'batman';

![Étape 2.7 : requêtes de la question 2](captures/02-requetes-etape-2-7.png)

Cassandra ne range pas les lignes par pseudo mais par token. Le token est un nombre calculé à partir du pseudo avec une fonction de hachage.
Les lignes sortent dans l'ordre des tokens, et cet ordre n'a rien à voir avec l'ordre alphabétique.
Le token sert à choisir les nœuds qui gardent la ligne, ce qui répartit les comptes dans tout le cluster.

### Question 3

La clé de partition est username, et la clé primaire est aussi username.
C'est la même colonne car la table n'a pas de clé de clustering : chaque tiroir contient un seul compte.
Le pseudo suffit donc pour trouver les nœuds et pour désigner la ligne.

## III Les surprises de CQL

### Question 4

Prédiction : pas d'erreur, la ligne d'Alice est remplacée par celle de Bob.

![Étape 3.1 : compte d'Alice](captures/03-insert-alice.png)

![Étape 3.1 : même pseudo pour Bob](captures/03-insert-bob.png)

On voit une seule ligne et il n'y a pas d'erreur.
Le nom d'Alice est écrasé par Bob, mais publisher vaut toujours Master 1 : Bob n'a pas donné cette colonne, donc elle n'a pas été touchée.

### Question 5

C'est un upsert (UPDATE + INSERT) : si la ligne existe, l'INSERT la met à jour, sinon il la crée.

### Question 6

![Étape 3.2 : INSERT avec IF NOT EXISTS](captures/03-if-not-exists.png)

Le résultat vaut False : le pseudo etudiant_1 existait déjà, donc l'INSERT n'a rien écrit. Chloé n'a pas pris le pseudo, il reste à Bob.

### Question 7

C'est une transaction légère (lightweight transaction, LWT). Elle utilise Paxos : les réplicas doivent se mettre d'accord avant d'écrire, ce qui demande plusieurs allers-retours et rend l'écriture beaucoup plus lente.
Utile : la création d'un compte, pour qu'un pseudo ne soit pris qu'une fois.
Inutile : publier un shout, car son shout_id (timeuuid) est toujours unique, ou suivre quelqu'un, car écrire deux fois la même ligne ne change rien.

### Question 8

En SQL, l'INSERT est refusé avec une erreur de clé primaire en double, et la ligne de Bob reste.
C'est moins cher car un seul serveur vérifie dans son index si la clé existe. Avec Cassandra, il faut mettre d'accord plusieurs nœuds avec Paxos.

### Question 9

![Étape 3.3 : compte avec un TTL de 60 secondes](captures/03-ttl.png)

Le TTL supprime automatiquement une donnée après un certain temps. Ici il passe de 60 à 34, puis la ligne disparaît.
Pour le code SMS valable 10 minutes : USING TTL 600.
Sans TTL, il faudrait stocker une date d'expiration, la vérifier à chaque lecture et lancer un script pour supprimer les vieux codes.
Autre exemple : un lien de réinitialisation de mot de passe valable 1 heure (TTL 3600).

### Question 10

![Étape 3.4 : les quatre requêtes](captures/03-devine-si-ca-passe.png)

| Numéro | Prédiction | Résultat | En SQL ? |
|---|---|---|---|
| 1 | oui | oui | oui |
| 2 | non | non | oui |
| 3 | non | non | oui |
| 4 | non | non | oui |

Car la règle est que Cassandra refuse une requête si le WHERE ne donne pas la clé de partition (username).

### Question 11

Avec des milliards de lignes sur 100 serveurs, sans la clé de partition Cassandra ne sait pas quels serveurs ont les lignes.
Il faudrait interroger les 100 serveurs et lire toute la table, ce qui serait très lent et chargerait tout le cluster.
Cassandra préfère refuser pour que chaque requête reste rapide. Une base SQL est en général sur un seul serveur, elle peut parcourir la table ou utiliser un index.

## IV Modéliser à partir des requêtes

### Question 12

| Table | Clé de partition | Clustering | PRIMARY KEY |
|---|---|---|---|
| following | username | followed | ((username), followed) |
| followers | username | follower | ((username), follower) |
| shouts_by_user | username, month | shout_id (DESC) | ((username, month), shout_id) |

![Étape 4.3 : les quatre tables](captures/04-describe-tables.png)

![Étape 4.4 : chargement des données](captures/04-copy.png)

### Question 13

R1 :
SELECT followed FROM following WHERE username = 'storm';

R2 :
SELECT count(*) FROM followers WHERE username = 'batman';

R3 :
SELECT toTimestamp(shout_id), body FROM shouts_by_user WHERE username = 'storm' AND month = '2026-12' LIMIT 20;

![Étape 4.5 : R1 et R2](captures/04-r1-r2.png)

![Étape 4.5 : R3](captures/04-r3.png)

R3 ne lit que le tiroir de décembre. Pour avoir 20 shouts, l'application doit refaire la requête avec le mois d'avant ('2026-11'), puis encore avant, jusqu'à en avoir 20.

### Question 14

Il faut deux écritures, une par table :

INSERT INTO following (username, followed) VALUES ('etudiant_1', 'storm');

INSERT INTO followers (username, follower) VALUES ('storm', 'etudiant_1');

![Étape 4.6 : etudiant_1 suit storm](captures/04-suivre-storm.png)

On garde deux tables car chacune répond à une question : following pour R1 et followers pour R2. Avec une seule table, une des deux questions n'aurait pas la clé de partition, et il n'y a pas de jointure.

### Question 15

Avec ((month), shout_id), tous les shouts du mois vont dans le même tiroir. Il devient énorme et toutes les écritures arrivent sur les mêmes nœuds.
Avec ((username), shout_id), chaque compte a son tiroir, mais il grossit tous les mois sans jamais s'arrêter.
Avec ((username, month), shout_id), il y a un tiroir par compte et par mois : les tiroirs restent petits et sont répartis sur tout le cluster.

### Question 16

Batman aurait un seul follower, et Cassandra n'afficherait pas d'erreur.
Sans follower dans la clé, le tiroir batman ne contient qu'un seul dossier. Chaque nouveau follower écrase le précédent (upsert), donc il ne reste que le dernier écrit.

## V Arrêter des serveurs

### Prédictions

| Nœuds arrêtés | ONE | QUORUM | ALL |
|---|---|---|---|
| Aucun | oui | oui | oui |
| cass3 | oui | oui | non |
| cass3 et cass2 | oui | non | non |

### Question 17

| Nœuds arrêtés | ONE | QUORUM | ALL |
|---|---|---|---|
| Aucun | oui | oui | oui |
| cass3 | oui | oui | non |
| cass3 et cass2 | oui | non | non |

![Étape 5.2 : aucun nœud arrêté](captures/05-aucun-arret.png)

![Étape 5.3 : cass3 est DN](captures/05-status-cass3.png)

![Étape 5.3 : lectures sans cass3](captures/05-cass3-arrete.png)

![Étape 5.4 : cass2 et cass3 sont DN](captures/05-status-cass2-cass3.png)

![Étape 5.4 : lectures sans cass2 et cass3](captures/05-cass2-cass3-arretes.png)

Les résultats sont les mêmes que les prédictions. La lecture passe s'il reste assez de copies en marche : 1 pour ONE, 2 pour QUORUM, 3 pour ALL.
En ONE avec deux nœuds arrêtés, on n'est pas sûr de lire la dernière valeur : le nœud qui répond a peut-être raté une écriture.

### Question 18

![Étape 5.5 : écritures pendant la panne](captures/05-ecritures-panne.png)

L'écriture simple réussit, car en ONE un seul nœud suffit.
L'inscription échoue : avec IF NOT EXISTS, une majorité de copies (2 sur 3) doit se mettre d'accord, même en ONE. L'erreur parle du niveau SERIAL, avec 2 copies demandées et 1 seule en marche.

![Étape 5.6 : les trois nœuds relancés](captures/05-noeuds-relances.png)

### Question 19

(a) ONE : le fil doit s'afficher vite, et ce n'est pas grave s'il manque un shout pendant un moment.
(b) QUORUM : il ne faut pas accepter l'ancien mot de passe. La lecture seule ne suffit pas, il faut aussi écrire en QUORUM. Comme 2 + 2 > 3, au moins une copie lue a la dernière valeur.
(c) ONE : un nombre de j'aime un peu en retard ne gêne personne.

## VI Pour les binômes rapides

### 6.1 Chercher par éditeur

CREATE INDEX users_publisher_idx ON users (publisher) USING 'sai';

![Étape 6.1 : recherche par éditeur avec un index SAI](captures/06-index-sai.png)

La requête 2 passe maintenant sans ALLOW FILTERING : il y a 269 comptes Marvel Comics.
Ce n'est pas une bonne solution si la requête est très fréquente, car sans la clé de partition il faut interroger plusieurs nœuds. Il vaut mieux créer une table rangée par éditeur.

### 6.2 Aucun maître

![Étape 6.2 : lecture depuis cass2 sans cass1](captures/06-sans-cass1.png)

On lit batman depuis cass2 alors que cass1 est arrêté. Cela prouve qu'il n'y a pas de maître : chaque nœud peut répondre aux requêtes.

### 6.3 Voir les classeurs

![Étape 6.3 : fichiers avant et après un ajout](captures/06-classeurs.png)

Après l'ajout d'un compte et un nouveau flush, il y a un fichier de plus (nb-2-big-Data.db). L'ancien est toujours là : Cassandra ne modifie pas ses fichiers, il en écrit un nouveau.
