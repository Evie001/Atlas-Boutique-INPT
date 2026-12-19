-- Schéma dbo unique : chaîne de propriété commune aux vues et aux procédures.
IF TYPE_ID('dbo.Panier') IS NULL
 EXEC('CREATE TYPE dbo.Panier AS TABLE(ProduitId int PRIMARY KEY, Quantite int NOT NULL)');
GO
