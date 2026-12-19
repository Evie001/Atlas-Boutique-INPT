SET NOCOUNT ON;
IF DB_NAME()<>N'AtlasBoutique' THROW 52800,'Base incorrecte',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_not_trusted=1 OR is_disabled=1)
 OR EXISTS(SELECT 1 FROM sys.triggers WHERE is_disabled=1)
 THROW 52801,'Contraintes ou declencheurs inactifs',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys fk WHERE NOT EXISTS(
 SELECT 1 FROM sys.indexes i WHERE i.object_id=fk.parent_object_id AND i.is_disabled=0 AND NOT EXISTS(
 SELECT 1 FROM sys.foreign_key_columns k WHERE k.constraint_object_id=fk.object_id
 AND NOT EXISTS (SELECT 1 FROM sys.index_columns ic WHERE ic.index_id=i.index_id AND ic.object_id=i.object_id
 AND ic.key_ordinal=k.constraint_column_id AND ic.column_id=k.parent_column_id))))
 THROW 52802,'Cle etrangere sans index',1;
SELECT COUNT(*) AS Clients FROM dbo.Client;
SELECT COUNT(*) AS Categories FROM dbo.Categorie;
SELECT COUNT(*) AS Produits FROM dbo.Produit;
SELECT COUNT(*) AS Commandes FROM dbo.Commande WHERE Id<=100000;
SELECT COUNT_BIG(*) AS Lignes FROM dbo.Ligne WHERE CommandeId<=100000;
SELECT COUNT(*) AS Paiements FROM dbo.Paiement WHERE CommandeId<=100000;
SELECT COUNT(*) AS Colis FROM dbo.Livraison WHERE CommandeId<=100000;
SELECT Statut,COUNT(*) AS Effectif FROM dbo.Commande WHERE Id<=100000 GROUP BY Statut ORDER BY Statut;
DECLARE @ca decimal(24,2),@n int;
SELECT @ca=SUM(MontantTTC),@n=COUNT(DISTINCT CommandeId) FROM dbo.vVentes WHERE CommandeId<=100000;
SELECT @ca AS CA_TTC,@n AS Ventes;
IF @ca<>103786122.61 OR @n<>89400 OR (SELECT COUNT_BIG(*) FROM dbo.Ligne WHERE CommandeId<=100000)<>300000
 THROW 52803,'Le lot de reference a change',1;
IF EXISTS(SELECT 1 FROM dbo.vCommandes WHERE Id<=100000 AND (TotalTTC<=0 OR
 NetPaye<>CASE WHEN Statut IN ('ANNULEE','ATTENTE') THEN 0 ELSE TotalTTC END))
 THROW 52804,'Anomalie de rapprochement',1;
PRINT 'OK - jeu initial, rapprochement des paiements et index de cles etrangeres';
GO
