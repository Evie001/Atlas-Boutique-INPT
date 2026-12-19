:ON ERROR EXIT
-- Depuis la racine du projet, sqlcmd ou SSMS en mode SQLCMD.
:r sql/00_database.sql
:r sql/01_schemas.sql
:r sql/02_tables.sql
:r sql/03_index.sql
:r sql/04_vues.sql
:r sql/05_fonctions.sql
:r sql/06_procedures.sql
:r sql/07_triggers.sql
:r sql/08_securite.sql
:r sql/09_jeu_de_donnees.sql
GO
:r sql/99_tests/controle.sql
GO
