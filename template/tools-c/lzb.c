/* lzb.c - compression des fichiers de donnees (.DAT) du portage, decompresses par le 68030
 * (src/paquets.i, lzb_morceau) pendant l'ecran de chargement.
 *
 * Usage : lzb entree sortie
 *
 * Format (gros-boutiste) : "LZB1", taille decompressee U (long), ecart D (long), puis des
 * sequences : jeton (4 bits hauts : L, nombre de litteraux ; 4 bits bas : M, longueur de la
 * copie - 4), si L = 15 : octets ajoutes tant qu'ils valent 255 (comme LZ4), les L litteraux ;
 * fin si U octets sont produits ; sinon distance (mot, 1-65535), si M = 15 : octets ajoutes
 * comme pour L, puis la copie de M + 4 octets depuis la sortie, a la distance (peut se
 * recouvrir) ; fin si U octets sont produits.
 * Decompression sur place : le flux est lu a l'adresse destination + D (D calcule ici : la
 * sortie ne rattrape jamais la lecture), le tampon doit faire max(U, D + taille du flux).
 * Recherche des copies : chaines de hachage (4 octets), parcours limite, choix paresseux
 * (une position plus loin si la copie y est plus longue).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define FENETRE 65535
#define MINI 4
#define HBITS 16
#define PROFONDEUR 512
#define COPIE_MAXI 32768 /* (decompression par tranches : une copie tient dans une VBL) */

static unsigned char *src, *dst;
static long n, nd;
static int *tete, *prec;

static unsigned hache(long i)
{
	unsigned v = src[i] | src[i + 1] << 8 | src[i + 2] << 16 | (unsigned)src[i + 3] << 24;
	return (v * 2654435761u) >> (32 - HBITS);
}

static void inserer(long i)
{
	if (i + MINI > n)
		return;
	unsigned h = hache(i);
	prec[i] = tete[h];
	tete[h] = (int)i;
}

/* plus longue copie pour la position i -> longueur (0 si < MINI), distance dans *dist */
static long chercher(long i, long *dist)
{
	long meilleure = 0;
	if (i + MINI > n)
		return 0;
	int j = tete[hache(i)];
	for (int k = 0; j >= 0 && k < PROFONDEUR && i - j <= FENETRE; k++, j = prec[j]) {
		if (src[j + meilleure] != src[i + meilleure])
			continue;
		long l = 0;
		while (i + l < n && src[j + l] == src[i + l])
			l++;
		if (l > meilleure) {
			meilleure = l;
			*dist = i - j;
		}
	}
	if (meilleure > COPIE_MAXI)
		meilleure = COPIE_MAXI;
	return meilleure >= MINI ? meilleure : 0;
}

static void longueur(long v)
{
	while (v >= 255) {
		dst[nd++] = 255;
		v -= 255;
	}
	dst[nd++] = (unsigned char)v;
}

int main(int argc, char **argv)
{
	if (argc != 3) {
		fprintf(stderr, "usage : lzb entree sortie\n");
		return 1;
	}
	FILE *f = fopen(argv[1], "rb");
	if (!f) {
		perror(argv[1]);
		return 1;
	}
	fseek(f, 0, SEEK_END);
	n = ftell(f);
	fseek(f, 0, SEEK_SET);
	src = malloc(n + 8);
	dst = malloc(n + n / 64 + 64);
	tete = malloc(sizeof(int) << HBITS);
	prec = malloc(sizeof(int) * (n + 1));
	if (fread(src, 1, n, f) != (size_t)n)
		return 1;
	fclose(f);
	memset(tete, 0xff, sizeof(int) << HBITS);
	long i = 0, lit = 0, ecart = 0;
	nd = 0;
	while (i < n) { /* positions < i deja dans les chaines */
		long d1 = 0, l1 = chercher(i, &d1);
		inserer(i);
		if (!l1) {
			i++;
			continue;
		}
		long d2 = 0, l2 = i + 1 < n ? chercher(i + 1, &d2) : 0;
		if (l2 > l1 + 1) { /* copie plus longue un octet plus loin : i reste un litteral */
			i++;
			continue;
		}
		long L = i - lit, M = l1 - MINI; /* sequence : litteraux [lit, i), puis la copie */
		dst[nd++] = (unsigned char)((L < 15 ? L : 15) << 4 | (M < 15 ? M : 15));
		if (L >= 15)
			longueur(L - 15);
		memcpy(dst + nd, src + lit, L);
		nd += L;
		dst[nd++] = (unsigned char)(d1 >> 8);
		dst[nd++] = (unsigned char)d1;
		if (M >= 15)
			longueur(M - 15);
		for (long k = i + 1; k < i + l1; k++)
			inserer(k);
		i += l1;
		lit = i;
		if (i - nd > ecart) /* sortie produite i, flux lu nd : ecart minimal */
			ecart = i - nd;
	}
	if (lit < n) { /* derniers litteraux */
		long L = n - lit;
		dst[nd++] = (unsigned char)((L < 15 ? L : 15) << 4);
		if (L >= 15)
			longueur(L - 15);
		memcpy(dst + nd, src + lit, L);
		nd += L;
	}
	ecart += 16; /* (marge : copies par mots longs) */
	if (ecart < 0)
		ecart = 0;
	/* verification : decompression sur place, dans un tampon de max(U, D + flux) */
	long t = n > ecart + nd ? n : ecart + nd;
	unsigned char *b = malloc(t);
	memcpy(b + ecart, dst, nd);
	long o = 0, p = ecart;
	while (o < n) {
		int jeton = b[p++];
		long L = jeton >> 4, M = (jeton & 15);
		if (L == 15) {
			int c;
			do { c = b[p++]; L += c; } while (c == 255);
		}
		for (long k = 0; k < L; k++) {
			if (o >= p) { fprintf(stderr, "lzb : sur place impossible (%ld)\n", o); return 1; }
			b[o++] = b[p++];
		}
		if (o >= n)
			break;
		long d = b[p] << 8 | b[p + 1];
		p += 2;
		if (M == 15) {
			int c;
			do { c = b[p++]; M += c; } while (c == 255);
		}
		M += MINI;
		for (long k = 0; k < M; k++) {
			if (o >= p) { fprintf(stderr, "lzb : sur place impossible (%ld)\n", o); return 1; }
			b[o] = b[o - d];
			o++;
		}
	}
	if (o != n || memcmp(b, src, n)) {
		fprintf(stderr, "lzb : verification echouee\n");
		return 1;
	}
	f = fopen(argv[2], "wb");
	if (!f) {
		perror(argv[2]);
		return 1;
	}
	unsigned char e[12] = {'L', 'Z', 'B', '1'};
	for (int k = 0; k < 4; k++) {
		e[4 + k] = (unsigned char)(n >> (24 - 8 * k));
		e[8 + k] = (unsigned char)(ecart >> (24 - 8 * k));
	}
	fwrite(e, 1, 12, f);
	fwrite(dst, 1, nd, f);
	fclose(f);
	printf("%s : %ld -> %ld octets (%.1f x), ecart %ld\n", argv[2], n, nd + 12,
	       (double)n / (nd + 12), ecart);
	return 0;
}
