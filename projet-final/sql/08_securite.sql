-- Les comptes sans login isolent les tests de la configuration de l'instance.
-- Seul le prestataire inscrit un encaissement. Le support ne peut que rembourser.
CREATE OR ALTER PROCEDURE dbo.Rembourser @CommandeId int, @Reference varchar(80), @Montant decimal(18,2) AS
 EXEC dbo.Payer @CommandeId,@Reference,'REMBOURSE',@Montant;
GO
IF NOT EXISTS(SELECT 1 FROM sys.masked_columns WHERE object_id=OBJECT_ID('dbo.Client') AND name='Email' AND is_masked=1)
 ALTER TABLE dbo.Client ALTER COLUMN Email ADD MASKED WITH (FUNCTION='email()');
GO
IF DATABASE_PRINCIPAL_ID('rSite') IS NULL CREATE ROLE rSite AUTHORIZATION dbo;
IF USER_ID('uSite') IS NULL CREATE USER uSite WITHOUT LOGIN;
IF IS_ROLEMEMBER('rSite','uSite')=0 ALTER ROLE rSite ADD MEMBER uSite;
GRANT SELECT ON OBJECT::dbo.vCatalogue TO rSite;
GRANT EXECUTE ON OBJECT::dbo.CreerClient TO rSite;
GRANT EXECUTE ON OBJECT::dbo.AjouterAdresse TO rSite;
GRANT EXECUTE ON OBJECT::dbo.SuiviClient TO rSite;
GRANT EXECUTE ON OBJECT::dbo.Commander TO rSite;
GO
IF DATABASE_PRINCIPAL_ID('rCatalogue') IS NULL CREATE ROLE rCatalogue AUTHORIZATION dbo;
IF USER_ID('uCatalogue') IS NULL CREATE USER uCatalogue WITHOUT LOGIN;
IF IS_ROLEMEMBER('rCatalogue','uCatalogue')=0 ALTER ROLE rCatalogue ADD MEMBER uCatalogue;
GRANT SELECT ON OBJECT::dbo.vCatalogue TO rCatalogue;
GRANT SELECT ON OBJECT::dbo.vStocks TO rCatalogue;
GRANT SELECT ON OBJECT::dbo.fnCategories TO rCatalogue;
GRANT EXECUTE ON OBJECT::dbo.EnregistrerProduit TO rCatalogue;
GRANT EXECUTE ON OBJECT::dbo.AjouterCategorie TO rCatalogue;
GO
IF DATABASE_PRINCIPAL_ID('rLogistique') IS NULL CREATE ROLE rLogistique AUTHORIZATION dbo;
IF USER_ID('uLogistique') IS NULL CREATE USER uLogistique WITHOUT LOGIN;
IF IS_ROLEMEMBER('rLogistique','uLogistique')=0 ALTER ROLE rLogistique ADD MEMBER uLogistique;
GRANT SELECT ON OBJECT::dbo.vStocks TO rLogistique;
GRANT SELECT ON OBJECT::dbo.vExpeditions TO rLogistique;
GRANT EXECUTE ON OBJECT::dbo.Approvisionner TO rLogistique;
GRANT EXECUTE ON OBJECT::dbo.Preparer TO rLogistique;
GRANT EXECUTE ON OBJECT::dbo.Expedier TO rLogistique;
GRANT EXECUTE ON OBJECT::dbo.Livrer TO rLogistique;
GO
IF DATABASE_PRINCIPAL_ID('rSupport') IS NULL CREATE ROLE rSupport AUTHORIZATION dbo;
IF USER_ID('uSupport') IS NULL CREATE USER uSupport WITHOUT LOGIN;
IF IS_ROLEMEMBER('rSupport','uSupport')=0 ALTER ROLE rSupport ADD MEMBER uSupport;
GRANT SELECT ON OBJECT::dbo.vCommandes TO rSupport;
GRANT EXECUTE ON OBJECT::dbo.FicheClient TO rSupport;
GRANT EXECUTE ON OBJECT::dbo.Annuler TO rSupport;
GRANT EXECUTE ON OBJECT::dbo.Rembourser TO rSupport;
GO
IF DATABASE_PRINCIPAL_ID('rComptabilite') IS NULL CREATE ROLE rComptabilite AUTHORIZATION dbo;
IF USER_ID('uComptabilite') IS NULL CREATE USER uComptabilite WITHOUT LOGIN;
IF IS_ROLEMEMBER('rComptabilite','uComptabilite')=0 ALTER ROLE rComptabilite ADD MEMBER uComptabilite;
GRANT SELECT ON OBJECT::dbo.vCommandes TO rComptabilite;
GRANT SELECT ON OBJECT::dbo.vEncaissements TO rComptabilite;
GO
IF DATABASE_PRINCIPAL_ID('rDirection') IS NULL CREATE ROLE rDirection AUTHORIZATION dbo;
IF USER_ID('uDirection') IS NULL CREATE USER uDirection WITHOUT LOGIN;
IF IS_ROLEMEMBER('rDirection','uDirection')=0 ALTER ROLE rDirection ADD MEMBER uDirection;
GRANT SELECT ON OBJECT::dbo.vVentes TO rDirection;
GO
IF DATABASE_PRINCIPAL_ID('rPrestataire') IS NULL CREATE ROLE rPrestataire AUTHORIZATION dbo;
IF USER_ID('uPrestataire') IS NULL CREATE USER uPrestataire WITHOUT LOGIN;
IF IS_ROLEMEMBER('rPrestataire','uPrestataire')=0 ALTER ROLE rPrestataire ADD MEMBER uPrestataire;
GRANT EXECUTE ON OBJECT::dbo.Payer TO rPrestataire;
GO
GRANT EXECUTE, REFERENCES ON TYPE::dbo.Panier TO rSite;
GRANT UNMASK ON OBJECT::dbo.Client(Email) TO rSupport;
-- Lecture masquée pour le rapprochement comptable.
GO
CREATE OR ALTER VIEW dbo.vIdentifiants AS SELECT Id,Email FROM dbo.Client;
GO
GRANT SELECT ON dbo.vIdentifiants TO rComptabilite;
GO
-- Raccordement facultatif à un groupe Windows dédié, après vérification des droits hérités.
-- USE master;
-- CREATE LOGIN [DOMAINE\AtlasSite] FROM WINDOWS;
-- USE AtlasBoutique;
-- CREATE USER [DOMAINE\AtlasSite] FOR LOGIN [DOMAINE\AtlasSite];
-- ALTER ROLE rSite ADD MEMBER [DOMAINE\AtlasSite];
