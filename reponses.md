# TP Cassandra Lab 2 : Shoutter

Mohamed-Amine YAHYAOUI

## II. Prise en main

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
