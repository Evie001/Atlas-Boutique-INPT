-- AtlasBoutique | Interfaces en lecture, sans données de carte ni SELECT *.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER VIEW dbo.vCatalogue
AS
SELECT p.Id, p.Reference, p.Nom, p.CategorieId, c.Nom AS Categorie,
       p.PrixHT, p.TVA,
       CONVERT(decimal(15,2), ROUND(p.PrixHT * (1 + p.TVA / 100.0), 2)) AS PrixTTC,
       CONVERT(bit, CASE WHEN p.Stock > 0 THEN 1 ELSE 0 END) AS Disponible
FROM dbo.Produit AS p
JOIN dbo.Categorie AS c ON c.Id = p.CategorieId
WHERE p.Actif = 1;
GO
CREATE OR ALTER VIEW dbo.vStocks
AS
SELECT Id, Reference, Nom, Stock, Seuil, Actif,
       CONVERT(bit, CASE WHEN Stock < Seuil THEN 1 ELSE 0 END) AS SousSeuil
FROM dbo.Produit;
GO
-- Agréger séparément les deux relations 1:N pour éviter le produit des lignes
-- de commande par les tentatives de paiement. Un refus vaut zéro.
CREATE OR ALTER VIEW dbo.vCommandes
AS
WITH Articles AS (
    SELECT CommandeId, SUM(MontantTTC) AS TotalTTC
    FROM dbo.Ligne
    GROUP BY CommandeId
), Flux AS (
    SELECT CommandeId, SUM(CASE TypeOp WHEN 'ACCEPTE' THEN Montant
                             WHEN 'REMBOURSE' THEN -Montant ELSE 0 END) AS NetPaye
    FROM dbo.Paiement
    GROUP BY CommandeId
)
SELECT c.Id, c.ClientId, c.CommandeLe, c.Statut,
       CONVERT(decimal(24,2), ISNULL(a.TotalTTC, 0)) AS TotalTTC,
       CONVERT(decimal(24,2), ISNULL(f.NetPaye, 0)) AS NetPaye
FROM dbo.Commande AS c
LEFT JOIN Articles AS a ON a.CommandeId = c.Id
LEFT JOIN Flux AS f ON f.CommandeId = c.Id;
GO
CREATE OR ALTER VIEW dbo.vEncaissements
AS
SELECT p.Id, p.CommandeId, c.Statut, p.Reference, p.PayeLe, p.TypeOp, p.Montant,
       CASE p.TypeOp WHEN 'ACCEPTE' THEN p.Montant
                     WHEN 'REMBOURSE' THEN -p.Montant ELSE 0 END AS FluxTTC
FROM dbo.Paiement AS p
JOIN dbo.Commande AS c ON c.Id = p.CommandeId;
GO
-- Inclut les commandes à préparer qui n'ont pas encore de colis.
CREATE OR ALTER VIEW dbo.vExpeditions
AS
SELECT c.Id AS CommandeId, c.Statut, c.CommandeLe, a.Rue, a.Ville, a.CodePostal,
       l.Id AS LivraisonId, l.Transporteur, l.Suivi, l.ExpedieLe, l.LivreLe
FROM dbo.Commande AS c
JOIN dbo.Adresse AS a ON a.Id = c.LivraisonId
LEFT JOIN dbo.Livraison AS l ON l.CommandeId = c.Id
WHERE c.Statut IN ('PAYEE', 'PREPAREE', 'EXPEDIEE', 'LIVREE');
GO
-- Ventes payées hors annulations, par ligne et catégorie actuelle. La trésorerie nette
-- est traitée dans vEncaissements. Un remboursement ne désigne pas de produit.
CREATE OR ALTER VIEW dbo.vVentes
AS
SELECT c.Id AS CommandeId, c.ClientId, c.CommandeLe,
       l.ProduitId, p.CategorieId, l.Quantite, l.PrixHT, l.TVA, l.MontantTTC
FROM dbo.Commande AS c
JOIN dbo.Ligne AS l ON l.CommandeId = c.Id
JOIN dbo.Produit AS p ON p.Id = l.ProduitId
WHERE c.Statut IN ('PAYEE', 'PREPAREE', 'EXPEDIEE', 'LIVREE');
GO
