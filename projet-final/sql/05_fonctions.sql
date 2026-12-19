-- AtlasBoutique | Fonctions table en ligne, utilisables avec APPLY.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER FUNCTION dbo.fnSolde(@CommandeId int)
RETURNS TABLE AS RETURN
(
    SELECT Id AS CommandeId, Statut, TotalTTC, NetPaye,
           CASE WHEN Statut = 'ATTENTE' THEN TotalTTC - NetPaye ELSE 0 END AS ResteDu,
           CASE WHEN Statut = 'ANNULEE' THEN NetPaye ELSE 0 END AS ARestituer
    FROM dbo.vCommandes
    WHERE Id = @CommandeId
);
GO
-- Le paramètre NULL retourne la forêt complète. Profondeur relative à la racine
-- choisie. L'interface d'écriture crée uniquement de nouveaux noeuds.
CREATE OR ALTER FUNCTION dbo.fnCategories(@CategorieId int)
RETURNS TABLE AS RETURN
(
    WITH Arbre AS (
        SELECT Id, ParentId, Nom, 0 AS Profondeur
        FROM dbo.Categorie
        WHERE Id = @CategorieId OR (@CategorieId IS NULL AND ParentId IS NULL)
        UNION ALL
        SELECT f.Id, f.ParentId, f.Nom, a.Profondeur + 1
        FROM dbo.Categorie AS f
        JOIN Arbre AS a ON a.Id = f.ParentId
    )
    SELECT Id, ParentId, Nom, Profondeur FROM Arbre
);
GO
