// Extrait de beast-ste-1m/src/ecrans.inl (C++, AGT) : demande et detection de la disquette. Lie a Beast (charg_*,
// listes d'affichage, lire_dans, CHARG_ZONE) : a adapter. ouvrir() (fichier.h) l'appelle quand Fopen echoue.

// --- fichier.h : ouvrir() remplace Fopen
// Version disquettes (le jeu complet et le module des souterrains : docs/disquettes.md) : un fichier absent, alors que
// la disquette attendue (disque_voulu : 1 intro, titre, plaine ; 2 arbre, puits, jetpack ; 3 chateau, zone 10) n'est
// pas dans le lecteur, la fait demander (disque_attendre, ecrans.inl ; module : par la table du jeu), puis relire
#if (defined(PLAINE_1M) && ECRANS) || defined(SOUTER_OVL)
#define DISQUETTES
#endif
#if defined(DISQUETTES) && !defined(SOUTER_OVL)
static s16 disque_voulu;						// disquette des donnees en cours de lecture (0 : pas de demande)
static bool disque_attendre();					// (ecrans.inl) true : elle n'etait pas la, elle est demandee et inseree
#define DISQUE_VOULU(n) (disque_voulu = (n))
#else
#define DISQUE_VOULU(n) ((void)0)
#endif
static long ouvrir(const char *nom)
{
	long f = Fopen(nom, 0);
#ifdef DISQUETTES
	while (f < 0 && disque_attendre())
		f = Fopen(nom, 0);
#endif
	return f;
}

// --- ecrans.inl
// Version disquettes (docs/disquettes.md) : changement de disquette. Chaque disquette a son marqueur BEAST1M.Dn ;
// DISQUE.BIN (make_ecrans.py disque) : couleur du texte, puis les bandes fixes (16 lignes de CHARG_TXT_G mots) "Please
// insert disk one / two / three", dans la police des ecrans de chargement. Le message remplace le texte de l'ecran de
// chargement en cours, sinon il est seul sur un ecran noir (dans la zone de l'ecran en preparation, ou en haut du
// tas, libre a ce moment : les allocations suivent la lecture du fichier) ; la disquette est cherchee toutes les
// DISQUE_ATTENTE VBL.
static const s32 DISQUE_MSG = CHARG_ZONE - 4096;	// DISQUE.BIN : a la fin de la zone (apres le fichier de l'ecran)
static const s32 DISQUE_BOOT = DISQUE_MSG - 512;	// secteur de demarrage lu (Floprd)
static const s16 DISQUE_ATTENTE = 25;
extern "C" void disque_changement();			// (src/disque.s)

// la disquette n est-elle dans le lecteur A: ? Son secteur de demarrage, lu directement (le GEMDOS garde le
// repertoire de la precedente : le VBL du TOS, qui voit les changements, ne tourne pas pendant le jeu) : octets 8-10
// "B1n" (tools-py/disquettes.py)
static bool disque_dans_lecteur(s16 n, u8 *tampon)
{
	return Floprd(tampon, 0L, 0, 1, 0, 0, 1) == 0 && tampon[8] == 'B' && tampon[9] == '1' && tampon[10] == n;
}

static bool disque_marqueur(s16 n)
{
	char m[] = "BEAST1M.D0";
	m[9] = (char)('0' + n);
	long f = Fopen(m, 0);
	if (f < 0)
		return false;
	Fclose((short)f);
	return true;
}

static bool disque_attendre()
{
	s16 n = disque_voulu;
	if (n < 1 || n > 3 || disque_marqueur(n))	// (la bonne disquette est la : le fichier manque vraiment)
		return false;
	bool en_charg = vbl_texte == (void *)charg_vbl;	// (l'ecran de chargement est montre, son texte fini ou non)
	u8 *ecran = en_charg ? charg.ecran : disque_ecran ? disque_ecran : tas + ((tas_taille - CHARG_ZONE) & ~255);
	u16 *msg = (u16 *)(ecran + DISQUE_MSG);
	long nm = lire_dans("DISQUE.BIN", (u8 *)msg, 4096, false);
	const u16 *bande = nm >= 2 + 3 * CHARG_TXT_H * CHARG_TXT_G * 2 ? msg + 1 + (n - 1) * CHARG_TXT_H * CHARG_TXT_G : 0;
	static const u16 noir_msg[16] = { 0 };
	if (en_charg)
		charg.message = bande;
	else if (bande)								// ecran noir et le message
	{
		u32 *e = (u32 *)ecran;
		for (s16 k = 0; k < 8000; k++)
			e[k] = 0;
		charg_liste(ecran, noir_msg, msg[0]);
		charg.ecran = ecran;
		charg.message = bande;
		charg.fini = false;
		montrer_liste(liste_charg);
		vbl_texte = (void *)charg_vbl;
	}
	do
		attendre_vbl(DISQUE_ATTENTE);
	while (!disque_dans_lecteur(n, ecran + DISQUE_BOOT));
	disque_changement();						// (le GEMDOS relira son repertoire)
	if (en_charg)
	{
		charg.retracer = true;					// (texte fini : celui d'avant, une fois)
		charg.message = 0;
	}
	else if (bande)
	{
		charg.fini = true;
		vbl_texte = 0;
		charg.message = 0;
		liste_noire[0] = 0;
		liste_ecran(liste_noire, ecran, noir_msg);
		montrer_liste(liste_noire);
		attendre_vbl(1);
		*(volatile u8 *)0xffff8260 = 0;			// (basse resolution)
	}
	return true;
}
