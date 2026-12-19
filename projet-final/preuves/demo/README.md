# Démonstration du 19 décembre 2026

Les sept étapes ont été exécutées sur SQL Server 2025 Standard Developer. Les documents PDF décrivent la recette initiale. Cette deuxième exécution complète la recette avec un travail SQL Server Agent réussi.

| Étape | Résultat observé | Traces |
|---|---|---|
| 1. Installation | Réexécution sans duplication des 100 000 commandes et 300 000 lignes. | [Installation](01-installation.txt) · [Premier chargement et rejeu](01-recette-initiale.txt) |
| 2. Commande | Passage de ATTENTE à LIVREE avec deux colis. Total de 36,11 MAD avant remboursement. | [Parcours](02-commande.txt) |
| 3. Stock | Le second acheteur a attendu 4,009 s avant le refus 51003. La commande de test a ensuite été annulée et le stock rétabli. | [A](03-A.txt) · [B](03-B.txt) · [Refus](03-refus.txt) |
| 4. Sécurité | Sept profils contrôlés. Le site peut commander mais ne peut pas préparer la commande. | [Autorisations](04-acces.txt) |
| 5. Performance | À résultats identiques, les lectures passent de 199 à 2, de 1 640 à 12, de 339 619 à 328 et de 511 à 4. | [Mesures](05-plans/mesures.csv) · [Plans](05-plans/) |
| 6. Reprise | Deux témoins supprimés puis rétablis sur une copie en 6,264 s. Somme de contrôle de 600. | [Restauration](06-restauration.txt) |
| 7. Exploitation | Journal occupé à 5,28 %. Le travail manuel AtlasBoutique - Controle oral a réussi avec run_status = 1. | [Supervision](07-supervision.txt) · [Historique](07-job.txt) |

La supervision a précédé le lancement du travail manuel. SQL Server Agent a ensuite retrouvé son état initial arrêté. Les notifications par courriel et les exécutions planifiées restent à valider. Le compte local et le dossier de sauvegarde ont été masqués.
