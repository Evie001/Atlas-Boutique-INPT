# Atlas Boutique

**INPT · Filière AMOA · INE 1**  
Administration des bases de données • Projet intégré A • Microsoft SQL Server  
Anass Hsaini · El Kabli Mazine Mohammed · Maroua Atmani · Safae Ouhssain

**[Résultats des sept étapes de démonstration](preuves/demo/README.md)** · Reprise en 6,264 s et travail SQL Server Agent réussi.

Une boutique réserve toutes les lignes d’un panier à leur prix d’achat, encaisse en plusieurs fois et suit les colis jusqu’à la dernière réception. L’exercice couvre le cycle complet, les habilitations et la reprise après incident.

## Installation rapide

Utiliser une instance **Windows dédiée au laboratoire**, SQL Server 2022 ou 2025 Developer, avec authentification Windows et droits d’administration. Tests effectués avec SQL Server 2025 Standard Developer 17.0.1000.7 et sqlcmd ODBC 18. Prévoir 5 Go libres sur les volumes de données, journaux et sauvegardes pour un cycle de recette. SSMS permet de consulter les fichiers .sqlplan. Les tests ordinaires ne nécessitent ni SQL Server Agent ni accès Internet.

Extraire le ZIP, ouvrir PowerShell dans `projet-final`. Le point désigne l’instance locale par défaut. Pour une instance nommée, remplacer le point après -S par son nom. L’option -C accepte le certificat du serveur local de laboratoire.

```powershell
sqlcmd -S . -E -C -I -b -f 65001 -i Installer.sql
```

La commande appelle les lots 00 à 09 dans l’ordre puis vérifie les clés étrangères, les volumes et les règlements. Elle crée **AtlasBoutique** avec trois fichiers dans les dossiers par défaut. Elle s’arrête sur une base homonyme dépourvue de la marque du projet. La réexécution met à jour les modules et conserve les données. Elle ne répare pas un schéma divergent. Les contrôles supposent que le lot initial n’a pas été modifié par des opérations métier ultérieures.

Le premier import est transactionnel. Attendre le message **OK** et vérifier le code de sortie. Le passage suivant doit afficher « Historique déjà chargé ». Le jeu initial compte 10 000 clients, 2 000 produits, 100 000 commandes et 300 000 lignes. Les résultats de référence et les preuves du double passage figurent dans `preuves/rejeu.txt`.

## Exécution et contrôles

Dans la même console, chaque commande utilise une connexion indépendante. Avec SSMS, sélectionner AtlasBoutique pour les scripts métier et conserver les paramètres ANSI par défaut. Les fichiers SQL sont en UTF-8.

```powershell
sqlcmd -S . -E -C -I -b -f 65001 -d AtlasBoutique -i sql/99_tests/parcours.sql
sqlcmd -S . -E -C -I -b -f 65001 -d AtlasBoutique -i sql/99_tests/fonctionnels.sql
sqlcmd -S . -E -C -I -b -f 65001 -d AtlasBoutique -i sql/99_tests/securite.sql
sqlcmd -S . -E -C -I -b -f 65001 -d AtlasBoutique -i sql/10_requetes.sql -o resultats.txt
sqlcmd -S . -E -C -I -b -f 65001 -d AtlasBoutique -i sql/13_supervision.sql
```

Les 28 requêtes de reporting utilisent une clôture fixe au 1er janvier 2026. Le parcours et les essais négatifs annulent leurs écritures. Les valeurs IDENTITY consommées ne sont jamais réutilisées.

### Deux sessions pour la dernière unité

Sur le jeu de démonstration, ouvrir deux fenêtres SSMS sur AtlasBoutique. Exécuter `sql/99_tests/session_A.sql` puis, environ deux secondes après, `session_B.sql` dans l’autre fenêtre. A conserve le verrou six secondes. B reçoit 51003. A vérifie l’attente, annule sa commande de test et restitue le stock. La commande annulée et son historique restent consultables. Exécuter une seule paire à la fois car elle partage une table temporaire globale.

### Mesures et restauration

Ouvrir `sql/11_optimisations.sql` dans SSMS ou exécuter `.\Mesurer.ps1 -Instance .` avec Windows PowerShell lorsque la politique locale autorise les scripts. Le banc crée des index expérimentaux dans une transaction et les annule à la fin. En cas d’interruption, fermer la connexion ou effectuer ROLLBACK avant toute reprise. Le script PowerShell exporte les nouveaux résultats sous `mesures/`. Les mesures originales, huit plans réels et leurs lectures sont dans `preuves/`.

```powershell
sqlcmd -S . -E -C -I -b -f 65001 -d master -i sql/99_tests/restauration.sql
sqlcmd -S . -E -C -I -b -f 65001 -d master -i sql/99_tests/secours.sql
```

Les scénarios utilisent des bases de secours à noms uniques. Seules les copies de l’essai sont supprimées après validation. Les fichiers de sauvegarde compressés annoncés dans la console restent sur le serveur. Prévoir leur conservation ou leur suppression contrôlée après les essais. En cas d’échec, examiner les copies et les traces avant de relancer.

### Configuration liée à l’instance

- Les utilisateurs de recette sont sans login. Pour une intégration Windows, contrôler les privilèges hérités et paramétrer le groupe dédié dans `sql/99_tests/connexion_windows.sql`. Le script ne fait rien tant que le groupe reste NULL.
- Le lot 12 affiche par défaut les cinq travaux. L’installation nécessite SQL Server Agent, un opérateur et Database Mail configurés. Les horaires restent désactivés après installation. Suivre le manuel 10 avant mise en service, notamment pour la première complète.
- Le lot 13 consulte Query Store, les fichiers, les sauvegardes et les travaux. Le démarrage de la session Extended Events nécessite @Activer = 1. La surveillance cible uniquement la base du projet.
- Pendant la recette, SQL Server Agent était arrêté. Les définitions ont été testées dans une transaction annulée et la session Extended Events a été testée temporairement. Lors de la seconde démonstration, Agent a été démarré temporairement et le travail manuel a réussi. Les notifications et les horaires automatiques restent à tester. Le script facultatif `sql/99_tests/job_demo.sql` crée et lance un contrôle manuel sans planification sur une telle instance.

## Guide des livrables

| N° | Document ou répertoire |
|---|---|
| 01 | [Cahier des charges et 30 règles](docs/01_cahier_des_charges.pdf) |
| 02 | [MCD, MLD, MPD et normalisation](docs/02_conception/Modeles.pdf) · [Dictionnaire](docs/02_conception/Dictionnaire.pdf) |
| 03 | [Scripts numérotés et tests](sql/) · [Installation](Installer.sql) |
| 04 | [Documentation technique](docs/04_documentation_technique.pdf) |
| 05 | [Distribution des données](docs/05_jeu_de_donnees.pdf) · [Générateur](sql/09_jeu_de_donnees.sql) |
| 06 | [Rapport des tests](docs/06_rapport_tests.pdf) · [Traces réelles](preuves/) |
| 07 | [Rapport d’optimisation](docs/07_rapport_optimisation.pdf) · [Mesures](preuves/mesures.csv) |
| 08 | [Matrice des droits](docs/08_matrice_droits.xlsx) |
| 09 | [Sauvegardes et trois scénarios](docs/09_sauvegarde_restauration.pdf) |
| 10 | [Manuel d’administration](docs/10_manuel_administration.pdf) |
| 11 | [Présentation](docs/11_soutenance.pdf) · [Déroulé de la démonstration](DEMONSTRATION.md) |

## Méthode et transparence

Le sujet provient du chapitre 6 du cours de N. Kerzazi, pages 210 à 219. Les données sont entièrement synthétiques. L’assistant OpenAI Codex a servi à concevoir le modèle, écrire les scripts, générer les documents et conduire les essais sur SQL Server. Les résultats d’exécution fournis distinguent les mesures des objectifs d’exploitation. Cette archive présente les fichiers du projet. Elle ne contient pas d’historique Git ni d’attribution individuelle des contributions.

## Tableau de bord

Après extraction de l’archive, ouvrir [index.html](docs/interface/index.html) dans un navigateur. Cette interface hors ligne présente un instantané des vues SQL vVentes et vStocks et des résultats de la démonstration. Elle ne se connecte pas au serveur.

![Onglet Ventes : chiffre d’affaires, commandes, panier moyen et ventes mensuelles 2024–2025](docs/interface/ventes.png)

![Onglet Stock : références sous le seuil, ruptures et priorités de réapprovisionnement](docs/interface/stock.png)

![Onglet Démonstration : recette SQL Server et lectures logiques avant et après optimisation](docs/interface/recette.png)
