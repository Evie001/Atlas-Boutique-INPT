-- AtlasBoutique | Tableau de bord et contrôles métier en lecture seule.
-- Exécuter le lot entier. Fenêtre d'analyse UTC [début, fin[ de deux ans.
-- CA commercial = TTC à la commande, payé hors annulations. Les flux comptables
-- tiennent compte des remboursements à la date de l'opération (Q17).
SET NOCOUNT ON;
DECLARE @fin date='20260101', @debut date='20240101';

-- Q01 · Quel CA mensuel par catégorie de rattachement et quelle variation relative ?
-- Le calendrier conserve les mois sans vente. Taux NULL si la base de comparaison est nulle.
;WITH mois AS (
    SELECT @debut AS m UNION ALL SELECT DATEADD(month,1,m) FROM mois WHERE DATEADD(month,1,m)<@fin
), ventes AS (
    SELECT DATEFROMPARTS(YEAR(CommandeLe),MONTH(CommandeLe),1) AS m,CategorieId,
           CAST(SUM(MontantTTC) AS decimal(22,2)) AS CA
    FROM dbo.vVentes WHERE CommandeLe>=@debut AND CommandeLe<@fin
    GROUP BY DATEFROMPARTS(YEAR(CommandeLe),MONTH(CommandeLe),1),CategorieId
), serie AS (
    SELECT m.m,c.Id,c.Nom,ISNULL(v.CA,0) AS CA,
           LAG(ISNULL(v.CA,0)) OVER (PARTITION BY c.Id ORDER BY m.m) AS Precedent
    FROM mois m CROSS JOIN dbo.Categorie c
    LEFT JOIN ventes v ON v.CategorieId=c.Id AND v.m=m.m
    WHERE EXISTS (SELECT 1 FROM dbo.Produit p WHERE p.CategorieId=c.Id)
)
SELECT m AS Mois,Id,Nom,CA,Precedent,
       CAST(100.0*(CA-Precedent)/NULLIF(Precedent,0) AS decimal(18,2)) AS EvolutionPct
FROM serie ORDER BY m,Id;

-- Q02 · Quelle est la tendance du CA total sur trois mois glissants ?
;WITH totaux AS (
    SELECT EOMONTH(CommandeLe) AS Mois,SUM(MontantTTC) AS CA
    FROM dbo.vVentes WHERE CommandeLe>=@debut AND CommandeLe<@fin
    GROUP BY EOMONTH(CommandeLe)
)
SELECT Mois,CA,CAST(AVG(CA) OVER (ORDER BY Mois ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
       AS decimal(22,2)) AS MoyenneMobile FROM totaux ORDER BY Mois;

-- Q03 · Quelles sont les dix références les plus vendues du quatrième trimestre 2025 ?
SELECT TOP (10) p.Reference,p.Nom,SUM(v.Quantite) AS Unites,SUM(v.MontantTTC) AS CA
FROM dbo.vVentes v JOIN dbo.Produit p ON p.Id=v.ProduitId
WHERE v.CommandeLe>=DATEADD(quarter,-1,@fin) AND v.CommandeLe<@fin
GROUP BY p.Reference,p.Nom ORDER BY Unites DESC,p.Reference;

-- Q04 · Quelles références n'ont jamais donné lieu à une vente au jour de clôture ?
SELECT p.Id,p.Reference,p.Nom,p.Actif FROM dbo.Produit p
WHERE NOT EXISTS (SELECT 1 FROM dbo.vVentes v WHERE v.ProduitId=p.Id AND v.CommandeLe<@fin)
ORDER BY p.Id;

-- Q05 · Qui n'a passé aucune commande depuis six mois, y compris les inscrits sans achat ?
SELECT cl.Id,cl.Nom,MAX(c.CommandeLe) AS DerniereCommande
FROM dbo.Client cl LEFT JOIN dbo.Commande c ON c.ClientId=cl.Id AND c.CommandeLe<@fin
WHERE cl.CreeLe<@fin GROUP BY cl.Id,cl.Nom
HAVING MAX(c.CommandeLe)<DATEADD(month,-6,@fin) OR MAX(c.CommandeLe) IS NULL
ORDER BY DerniereCommande,cl.Id;

-- Q06 · Quel panier moyen par client acheteur ? Un panier compte une fois, quel que soit le nombre de lignes.
SELECT ClientId,COUNT(*) AS Paniers,CAST(AVG(TotalTTC) AS decimal(18,2)) AS PanierMoyen
FROM dbo.vCommandes WHERE CommandeLe>=@debut AND CommandeLe<@fin
AND Statut IN ('PAYEE','PREPAREE','EXPEDIEE','LIVREE')
GROUP BY ClientId ORDER BY ClientId;

-- Q07 · Quel délai de la commande à la livraison par transporteur ? Un délai par colis livré.
SELECT l.Transporteur,COUNT(*) AS Colis,
       CAST(AVG(DATEDIFF_BIG(second,c.CommandeLe,l.LivreLe)/3600.0) AS decimal(12,2)) AS HeuresMoyennes
FROM dbo.Livraison l JOIN dbo.Commande c ON c.Id=l.CommandeId
WHERE l.LivreLe>=@debut AND l.LivreLe<@fin GROUP BY l.Transporteur ORDER BY HeuresMoyennes;

-- Q08 · Quels produits actifs sont sous le seuil d'alerte aujourd'hui ?
SELECT Reference,Nom,Stock,Seuil,Seuil-Stock AS Manque FROM dbo.vStocks
WHERE Actif=1 AND SousSeuil=1 ORDER BY Manque DESC,Reference;

-- Q09 · Quelle fraction cumulée du CA réalisent les clients classés du premier au dernier ?
-- Id départage les ex æquo pour le cumul, qui vaut 100 % à la dernière ligne.
;WITH clients AS (
    SELECT ClientId,SUM(MontantTTC) AS CA FROM dbo.vVentes
    WHERE CommandeLe>=@debut AND CommandeLe<@fin GROUP BY ClientId
), parts AS (
    SELECT ClientId,CA,DENSE_RANK() OVER (ORDER BY CA DESC) AS Rang,
        SUM(CA) OVER (ORDER BY CA DESC,ClientId ROWS UNBOUNDED PRECEDING) AS Cumul,
        SUM(CA) OVER () AS Total FROM clients
)
SELECT Rang,ClientId,CA,CAST(100.0*CA/NULLIF(Total,0) AS decimal(10,4)) AS PartPct,
       CAST(100.0*Cumul/NULLIF(Total,0) AS decimal(10,4)) AS PartCumuleePct
FROM parts ORDER BY CA DESC,ClientId;

-- Q10 · Où se place chaque catégorie dans le catalogue ? Parcours récursif, racines comprises.
;WITH arbre AS (
    SELECT Id,CAST(Nom AS nvarchar(max)) AS Chemin,0 AS Niveau FROM dbo.Categorie WHERE ParentId IS NULL
    UNION ALL
    SELECT c.Id,CONCAT(a.Chemin,N' / ',c.Nom),a.Niveau+1
    FROM dbo.Categorie c JOIN arbre a ON c.ParentId=a.Id
)
SELECT Id,Niveau,Chemin FROM arbre ORDER BY Chemin OPTION (MAXRECURSION 100);

-- Q11 · Quels sont les trois meilleurs produits de chaque catégorie par chiffre d'affaires ?
;WITH ventes AS (
    SELECT CategorieId,ProduitId,SUM(MontantTTC) AS CA FROM dbo.vVentes
    WHERE CommandeLe>=@debut AND CommandeLe<@fin GROUP BY CategorieId,ProduitId
), classement AS (
    SELECT CategorieId,ProduitId,CA,
           ROW_NUMBER() OVER (PARTITION BY CategorieId ORDER BY CA DESC,ProduitId) AS Position
    FROM ventes
)
SELECT CategorieId,Position,ProduitId,CA FROM classement WHERE Position<=3 ORDER BY CategorieId,Position;

-- Q12 · Combien de nouveaux acheteurs par mois de première vente ?
;WITH premier AS (
    SELECT ClientId,MIN(CommandeLe) AS Achat FROM dbo.vVentes WHERE CommandeLe<@fin GROUP BY ClientId
)
SELECT EOMONTH(Achat) AS Mois,COUNT(*) AS Nouveaux FROM premier WHERE Achat>=@debut
GROUP BY EOMONTH(Achat) ORDER BY Mois;

-- Q13 · Combien de jours s'écoulent entre deux achats du même client ?
;WITH achats AS (
    SELECT ClientId,CommandeLe,LAG(CommandeLe) OVER (PARTITION BY ClientId ORDER BY CommandeLe,Id) AS Precedent
    FROM dbo.Commande WHERE Statut IN ('PAYEE','PREPAREE','EXPEDIEE','LIVREE') AND CommandeLe<@fin
)
SELECT COUNT(*) AS Recommandes,CAST(AVG(DATEDIFF(minute,Precedent,CommandeLe)/1440.0) AS decimal(12,2))
       AS JoursMoyens FROM achats WHERE Precedent IS NOT NULL AND CommandeLe>=@debut;

-- Q14 · Vers quelles villes les colis sont-ils expédiés ?
SELECT Ville,COUNT(*) AS Colis,COUNT(DISTINCT CommandeId) AS Commandes FROM dbo.vExpeditions
WHERE ExpedieLe>=@debut AND ExpedieLe<@fin GROUP BY Ville ORDER BY Colis DESC,Ville;

-- Q15 · Quel est le poids de chaque état dans le portefeuille de commandes de la période ?
SELECT Statut,COUNT(*) AS Commandes,SUM(TotalTTC) AS ValeurPaniers
FROM dbo.vCommandes WHERE CommandeLe>=@debut AND CommandeLe<@fin
GROUP BY Statut ORDER BY Commandes DESC;

-- Q16 · À quelle étape les clients annulent-ils leur commande ?
SELECT Ancien AS EtatAvantAnnulation,COUNT(*) AS Annulations FROM dbo.HistoriqueStatut
WHERE Nouveau='ANNULEE' AND ModifieLe>=@debut AND ModifieLe<@fin GROUP BY Ancien;

-- Q17 · Combien a-t-on réellement encaissé par mois, remboursements déduits ?
SELECT EOMONTH(PayeLe) AS Mois,SUM(CASE WHEN TypeOp='ACCEPTE' THEN Montant ELSE 0 END) AS Entrees,
       SUM(CASE WHEN TypeOp='REMBOURSE' THEN Montant ELSE 0 END) AS Sorties,SUM(FluxTTC) AS Net
FROM dbo.vEncaissements WHERE PayeLe>=@debut AND PayeLe<@fin
GROUP BY EOMONTH(PayeLe) ORDER BY Mois;

-- Q18 · Combien de commandes connaissent un refus puis un paiement accepté ?
SELECT COUNT(DISTINCT r.CommandeId) AS Reprises FROM dbo.Paiement r
WHERE r.TypeOp='REFUSE' AND r.PayeLe>=@debut AND r.PayeLe<@fin
AND EXISTS (SELECT 1 FROM dbo.Paiement a WHERE a.CommandeId=r.CommandeId AND a.TypeOp='ACCEPTE'
            AND a.PayeLe>r.PayeLe AND a.PayeLe<@fin);

-- Q19 · Quel montant représente chaque mode de règlement, en un ou plusieurs versements ?
;WITH paiements AS (
    SELECT CommandeId,COUNT(*) AS Versements,SUM(Montant) AS Brut FROM dbo.Paiement
    WHERE TypeOp='ACCEPTE' AND PayeLe>=@debut AND PayeLe<@fin GROUP BY CommandeId
)
SELECT Versements,COUNT(*) AS Dossiers,SUM(Brut) AS EncaisseAvantRemboursement FROM paiements
GROUP BY Versements ORDER BY Versements;

-- Q20 · Quelle est la valeur du stock actif aux prix de vente HT courants ?
SELECT c.Nom,SUM(p.Stock) AS Unites,SUM(p.Stock*p.PrixHT) AS ValeurHT
FROM dbo.Produit p JOIN dbo.Categorie c ON c.Id=p.CategorieId
WHERE p.Actif=1 GROUP BY c.Id,c.Nom ORDER BY ValeurHT DESC;

-- Q21 · Quelles références ont connu les plus fortes augmentations en pourcentage ?
SELECT TOP (15) p.Reference,h.ModifieLe,h.Ancien,h.Nouveau,
       CAST(100.0*(h.Nouveau-h.Ancien)/NULLIF(h.Ancien,0) AS decimal(18,2)) AS HaussePct
FROM dbo.HistoriquePrix h JOIN dbo.Produit p ON p.Id=h.ProduitId
WHERE h.Nouveau>h.Ancien AND h.ModifieLe>=@debut AND h.ModifieLe<@fin
ORDER BY HaussePct DESC,p.Reference,h.Id;

-- Q22 · Quelle taxe résulte de l'arrondi par ligne, ventilée par taux historique ?
SELECT TVA,SUM(Quantite*PrixHT) AS HT,SUM(MontantTTC-Quantite*PrixHT) AS Taxe,SUM(MontantTTC) AS TTC
FROM dbo.vVentes WHERE CommandeLe>=@debut AND CommandeLe<@fin GROUP BY TVA ORDER BY TVA;

-- Q23 · Quelles paires sont souvent achetées ensemble ? L'ordre strict évite de compter A/B et B/A.
SELECT TOP (10) a.ProduitId AS ProduitA,b.ProduitId AS ProduitB,COUNT(*) AS Paniers
FROM dbo.vVentes a JOIN dbo.Ligne b ON b.CommandeId=a.CommandeId AND b.ProduitId>a.ProduitId
WHERE a.CommandeLe>=@debut AND a.CommandeLe<@fin GROUP BY a.ProduitId,b.ProduitId
ORDER BY Paniers DESC,ProduitA,ProduitB;

-- Q24 · Quels colis attendent encore leur remise 48 heures après expédition à la clôture ?
SELECT Transporteur,Suivi,CommandeId,ExpedieLe FROM dbo.Livraison
WHERE ExpedieLe<=DATEADD(day,-2,@fin) AND (LivreLe IS NULL OR LivreLe>=@fin)
ORDER BY ExpedieLe,CommandeId;

-- Q25 · Existe-t-il un écart entre l'état mémorisé et le dernier événement ? Attendu : zéro.
;WITH etats AS (
    SELECT CommandeId,Nouveau,ROW_NUMBER() OVER(PARTITION BY CommandeId ORDER BY ModifieLe DESC,Id DESC) AS rn
    FROM dbo.HistoriqueStatut
)
SELECT COUNT(*) AS Incoherences FROM dbo.Commande c LEFT JOIN etats e ON e.CommandeId=c.Id AND e.rn=1
WHERE e.Nouveau IS NULL OR e.Nouveau<>c.Statut;

-- Q26 · Combien de commandes nécessitent plusieurs colis ?
;WITH envois AS (
    SELECT CommandeId,COUNT(*) AS Colis FROM dbo.Livraison
    WHERE ExpedieLe>=@debut AND ExpedieLe<@fin GROUP BY CommandeId
)
SELECT Colis,COUNT(*) AS Commandes FROM envois GROUP BY Colis ORDER BY Colis;

-- Q27 · Quelle part du catalogue actif est disponible par catégorie ?
SELECT CategorieId,Categorie,COUNT(*) AS Offres,SUM(CONVERT(int,Disponible)) AS Disponibles,
       CAST(100.0*AVG(CONVERT(decimal(10,4),Disponible)) AS decimal(6,2)) AS DisponibilitePct
FROM dbo.vCatalogue GROUP BY CategorieId,Categorie ORDER BY DisponibilitePct,CategorieId;

-- Q28 · Quel solde reste à régler sur les commandes en attente de la période ?
SELECT COUNT(*) AS Dossiers,SUM(TotalTTC-NetPaye) AS SoldeOuvert FROM dbo.vCommandes
WHERE Statut='ATTENTE' AND CommandeLe>=@debut AND CommandeLe<@fin;
GO
