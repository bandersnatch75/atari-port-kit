// Extract of beast-ste-1m/src/ecrans.inl (C++, AGT): floppy request and detection. Tied to Beast (charg_*,
// display lists, lire_dans, CHARG_ZONE): to adapt. ouvrir() (fichier.h) calls it when Fopen fails.

// --- fichier.h: ouvrir() replaces Fopen
// Floppy version (the full game and the underground module: docs/disquettes.md): a missing file, while
// the expected floppy (disque_voulu: 1 intro, title, plain; 2 tree, well, jetpack; 3 castle, zone 10) is
// not in the drive, has it requested (disque_attendre, ecrans.inl; module: through the game's table), then read again
#if (defined(PLAINE_1M) && ECRANS) || defined(SOUTER_OVL)
#define DISQUETTES
#endif
#if defined(DISQUETTES) && !defined(SOUTER_OVL)
static s16 disque_voulu;						// floppy of the data being read (0: no request)
static bool disque_attendre();					// (ecrans.inl) true: it was not there, it is requested and inserted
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
// Floppy version (docs/disquettes.md): floppy change. Each floppy has its marker BEAST1M.Dn;
// DISQUE.BIN (make_ecrans.py disque): colour of the text, then the fixed bands (16 lines of CHARG_TXT_G words) "Please
// insert disk one / two / three", in the loading screens' font. The message replaces the text of the current loading
// screen, otherwise it is alone on a black screen (in the area of the screen being prepared, or at the top of the
// heap, free at that moment: the allocations follow the reading of the file); the floppy is looked for every
// DISQUE_ATTENTE VBLs.
static const s32 DISQUE_MSG = CHARG_ZONE - 4096;	// DISQUE.BIN: at the end of the area (after the screen's file)
static const s32 DISQUE_BOOT = DISQUE_MSG - 512;	// boot sector read (Floprd)
static const s16 DISQUE_ATTENTE = 25;
extern "C" void disque_changement();			// (src/disque.s)

// is floppy n in drive A:? Its boot sector, read directly (the GEMDOS keeps the
// directory of the previous one: the TOS's VBL, which sees the changes, does not run during the game): bytes 8-10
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
	if (n < 1 || n > 3 || disque_marqueur(n))	// (the right floppy is there: the file is really missing)
		return false;
	bool en_charg = vbl_texte == (void *)charg_vbl;	// (the loading screen is shown, its text finished or not)
	u8 *ecran = en_charg ? charg.ecran : disque_ecran ? disque_ecran : tas + ((tas_taille - CHARG_ZONE) & ~255);
	u16 *msg = (u16 *)(ecran + DISQUE_MSG);
	long nm = lire_dans("DISQUE.BIN", (u8 *)msg, 4096, false);
	const u16 *bande = nm >= 2 + 3 * CHARG_TXT_H * CHARG_TXT_G * 2 ? msg + 1 + (n - 1) * CHARG_TXT_H * CHARG_TXT_G : 0;
	static const u16 noir_msg[16] = { 0 };
	if (en_charg)
		charg.message = bande;
	else if (bande)								// black screen and the message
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
	disque_changement();						// (the GEMDOS will read its directory again)
	if (en_charg)
	{
		charg.retracer = true;					// (text finished: the one before, once)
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
		*(volatile u8 *)0xffff8260 = 0;			// (low resolution)
	}
	return true;
}
