# Soutenance • Atlas Boutique

**10 minutes de présentation, 10 minutes de démonstration, 5 minutes de questions individuelles.** Le support est dans `docs/11_soutenance.pdf`.

## Préparation

Prévoir une instance de laboratoire vierge et le terminal dans le dossier extrait. Contrôler les droits de création, les dossiers de sauvegarde et l’espace disponible. Ouvrir les scripts dans SSMS et choisir AtlasBoutique après installation. Préparer deux connexions distinctes pour le dernier article. Tester SQL Server Agent sur la machine de soutenance et le contrôle manuel du script job_demo.sql avant le passage. Répéter la séquence complète deux fois.

L’installation sur instance vierge se joue en direct. Si elle dépasse deux minutes sur le poste retenu, prévoir son enregistrement conformément au sujet. La trace de recette du dépôt documente le résultat, elle ne tient pas lieu d’enregistrement.

## Présentation

| Temps | Pages | Fil conducteur |
|---|---|---|
| 0 à 2 min | 1 et 2 | Expliquer le contexte, les rôles et la concentration de 20 % des lignes sur 1 % des références. |
| 2 à 4 min | 3 et 4 | Distinguer le tarif actuel du prix facturé. Décrire la transition finale au dernier colis. |
| 4 à 6 min | 5 et 6 | Expliquer le verrou d’écriture, l’annulation en cas de panier incomplet et les accès minimaux. |
| 6 à 8 min | 7 | Comparer un plan et ses lectures. Justifier le coût de l’index. |
| 8 à 10 min | 8 et 9 | Présenter les objectifs de reprise, la preuve chronométrée et annoncer la démonstration. |

## Démonstration en direct

| Minute | Action | Critère visible |
|---|---|---|
| 0–2 | Lancer `sqlcmd -S . -E -C -I -b -f 65001 -i Installer.sql`. | 100 000 commandes, 300 000 lignes et contrôle OK. |
| 2–3 | Exécuter `sql/99_tests/parcours.sql`. | Deux paiements acceptés, deux colis et cinq événements. Montrer les 36,11 MAD avant l’avoir. |
| 3–5 | Exécuter le dernier bloc RG06 de `fonctionnels.sql`, puis `session_A.sql` et, deux secondes après, `session_B.sql`. | Refus de quantité, puis attente et erreur 51003. Vérifier la restitution finale. |
| 5–6 | Lancer `securite.sql` depuis le même sous-dossier. | Le site lit le catalogue mais ne prépare pas. Comparer les courriels du support et de la comptabilité. |
| 6–7 | Ouvrir les deux plans P1 sous `preuves` et leurs fichiers texte. Rejouer le lot 11 si nécessaire. | Pour les mêmes 135 commandes, Index Scan puis Index Seek, 199 puis 2 lectures lors de la recette. |
| 7–9 | Depuis master, exécuter `sql/99_tests/restauration.sql`. | Montrer la cible, les témoins 3 → 1 → 3 et la somme 600. Lire la nouvelle durée. |
| 9–10 | Avec Agent actif, exécuter `sql/99_tests/job_demo.sql`, puis `sql/13_supervision.sql`. | Montrer run_status = 1 et le taux d’occupation du journal. Le contrôle manuel reste sans horaire. |

## Questions à maîtriser

- **Pourquoi le prix est-il présent deux fois ?** Le catalogue indique le prix courant. La ligne fixe un engagement pris à la commande. Un changement du premier ne recalcule pas le second.
- **Pourquoi ne pas vérifier le stock par une simple lecture ?** Entre lecture et écriture, une autre session pourrait le consommer. La mise à jour conditionnelle et la transaction réservent toutes les lignes ou annulent le panier.
- **Que permet le compte du site ?** L’exécution des seules interfaces accordées et la lecture du catalogue. L’identité du client doit être déduite par le serveur web. Une compromission du site expose encore les opérations accessibles à ce rôle.
- **Quel est le coût de P2 ?** Les pages d’index contiennent désormais le montant. Elles occupent davantage de place et chaque nouvelle ligne entretient l’index. Il faut comparer leur intérêt aux écritures réelles.
- **Quelles pertes en cas de sinistre ?** L’objectif de quinze minutes suppose des journaux toutes les dix minutes et une copie indépendante dans les cinq minutes. L’heure effective du dernier journal exploitable détermine la perte réelle.
- **Une alerte peut-elle échouer ?** Oui. La notification de l’opérateur suppose Agent et Database Mail opérationnels. Un contrôle externe doit également détecter un service arrêté ou l’absence de sauvegarde.
