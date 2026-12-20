"""Controlled vocabularies shared by API validation, the outfit engine and the app.

Labels are pt-BR. Keys are stable ASCII identifiers stored in the database.
"""

from __future__ import annotations

CATEGORIES: dict[str, str] = {
    "top": "Parte de cima",
    "bottom": "Parte de baixo",
    "one_piece": "Peça única (vestido, macacão)",
    "outerwear": "Camada / casaco",
    "shoes": "Calçado",
    "bag": "Bolsa / mochila",
    "accessory": "Acessório",
}

SUBCATEGORIES: dict[str, list[str]] = {
    "top": ["camiseta", "camisa", "blusa", "regata", "polo", "tricô", "moletom", "cropped", "body"],
    "bottom": ["calça", "jeans", "bermuda", "short", "saia", "legging", "pantalona"],
    "one_piece": ["vestido", "macacão", "macaquinho", "conjunto"],
    "outerwear": ["blazer", "jaqueta", "casaco", "cardigã", "colete", "sobretudo", "corta-vento"],
    "shoes": ["tênis", "sapato social", "mocassim", "bota", "sandália", "rasteira", "scarpin", "chinelo", "sapatilha"],
    "bag": ["bolsa", "mochila", "pochete", "clutch", "tote"],
    "accessory": ["cinto", "lenço", "óculos", "chapéu", "boné", "colar", "brinco", "relógio", "gravata"],
}

# Subcategories that are only sensible in warm weather / informal contexts.
WARM_ONLY_SUBCATEGORIES = {"bermuda", "short", "regata", "sandália", "rasteira", "chinelo", "macaquinho", "cropped"}
OPEN_SHOES = {"sandália", "rasteira", "chinelo"}

OCCASIONS: dict[str, dict] = {
    # formality target range (1 = muito casual … 5 = black tie)
    "casual": {"label": "Dia a dia", "formality": (1, 3)},
    "trabalho": {"label": "Trabalho", "formality": (3, 4)},
    "trabalho_casual": {"label": "Trabalho casual", "formality": (2, 3)},
    "reuniao_importante": {"label": "Reunião importante", "formality": (4, 5)},
    "encontro": {"label": "Encontro", "formality": (2, 4)},
    "festa": {"label": "Festa", "formality": (3, 4)},
    "evento_formal": {"label": "Evento formal", "formality": (4, 5)},
    "academia": {"label": "Academia / esporte", "formality": (1, 1)},
    "viagem": {"label": "Viagem", "formality": (1, 2)},
    "casa": {"label": "Em casa", "formality": (1, 2)},
}

FITS = {"justo": "Justo", "ajustado": "Ajustado", "regular": "Regular", "solto": "Solto", "oversized": "Oversized"}

PATTERNS = {"liso": "Liso", "listrado": "Listrado", "xadrez": "Xadrez", "floral": "Floral", "poá": "Poá",
            "estampado": "Estampado", "animal_print": "Animal print", "texturizado": "Texturizado"}

SEASONS = {"verao": "Verão", "meia_estacao": "Meia-estação", "inverno": "Inverno"}

STYLE_TAGS = ["clássico", "minimalista", "esportivo", "romântico", "boho", "urbano", "elegante", "criativo",
              "despojado", "alfaiataria", "vintage", "praia", "streetwear", "moderno"]

COMFORT_REQUIREMENTS = ["sem salto", "tecidos respiráveis", "cintura confortável", "sem peças muito justas",
                        "sem decotes profundos", "fácil de lavar", "mobilidade"]

STYLE_GOALS = ["vestir melhor no trabalho", "usar mais o que já tenho", "comprar com mais segurança",
               "descobrir meu estilo", "decidir mais rápido", "renovar o visual"]

# Color vocabulary: key -> (label, reference hex, family). Families drive harmony rules.
# "neutral" pairs with everything; hue families are compared on the color wheel.
COLORS: dict[str, tuple[str, str, str]] = {
    "preto": ("Preto", "#1C1C1C", "neutral"),
    "branco": ("Branco", "#F7F7F2", "neutral"),
    "off_white": ("Off-white", "#EFE9DC", "neutral"),
    "cinza": ("Cinza", "#8C8C8C", "neutral"),
    "bege": ("Bege", "#D6C3A3", "neutral"),
    "caramelo": ("Caramelo", "#B07A44", "earth"),
    "marrom": ("Marrom", "#6B4A32", "earth"),
    "azul_marinho": ("Azul-marinho", "#1F2C4C", "neutral"),
    "jeans": ("Azul jeans", "#4A6A94", "neutral"),
    "azul": ("Azul", "#2F6DB5", "blue"),
    "azul_claro": ("Azul-claro", "#A9C8E8", "blue"),
    "verde": ("Verde", "#3E8E4F", "green"),
    "verde_oliva": ("Verde-oliva", "#6B6B3A", "earth"),
    "verde_militar": ("Verde-militar", "#4B5320", "earth"),
    "amarelo": ("Amarelo", "#E9C23A", "yellow"),
    "mostarda": ("Mostarda", "#C79A2B", "yellow"),
    "laranja": ("Laranja", "#E2722B", "orange"),
    "terracota": ("Terracota", "#B5583A", "orange"),
    "vermelho": ("Vermelho", "#C23B32", "red"),
    "vinho": ("Vinho", "#6E1F2E", "red"),
    "rosa": ("Rosa", "#E79AB4", "pink"),
    "pink": ("Pink", "#D6337A", "pink"),
    "lilas": ("Lilás", "#B79AD6", "purple"),
    "roxo": ("Roxo", "#5E3A87", "purple"),
    "dourado": ("Dourado", "#C9A646", "metallic"),
    "prateado": ("Prateado", "#BFC3C7", "metallic"),
}

# Approximate hue angle (degrees) per non-neutral family for analogous/complementary checks.
FAMILY_HUE = {"red": 0, "orange": 25, "yellow": 50, "green": 120, "blue": 215, "purple": 275, "pink": 330, "earth": 30}

MEASUREMENT_KEYS: dict[str, dict] = {
    "altura": {"label": "Altura", "unit": "cm", "how": "Descalço(a), de costas para a parede, do chão ao topo da cabeça."},
    "peso": {"label": "Peso", "unit": "kg", "how": "Opcional. Não é usado para julgar o corpo; só ajuda em algumas tabelas."},
    "busto": {"label": "Busto / peito", "unit": "cm", "how": "Fita na parte mais larga do busto ou peito, paralela ao chão, sem apertar."},
    "cintura": {"label": "Cintura", "unit": "cm", "how": "Na parte mais fina do tronco, ou onde você costuma usar a cintura da roupa."},
    "quadril": {"label": "Quadril", "unit": "cm", "how": "Na parte mais larga do quadril e bumbum, com os pés juntos."},
    "ombro": {"label": "Ombro", "unit": "cm", "how": "De uma ponta do ombro à outra, pelas costas."},
    "entrepernas": {"label": "Entrepernas", "unit": "cm", "how": "Da virilha até o chão, por dentro da perna, descalço(a)."},
    "braco": {"label": "Comprimento do braço", "unit": "cm", "how": "Da ponta do ombro ao punho, com o braço levemente dobrado."},
    "pescoco": {"label": "Pescoço", "unit": "cm", "how": "Na base do pescoço, deixando um dedo de folga."},
    "coxa": {"label": "Coxa", "unit": "cm", "how": "Na parte mais larga da coxa."},
    "pe": {"label": "Comprimento do pé", "unit": "cm", "how": "Do calcanhar ao dedo mais longo, em pé sobre uma folha."},
}

LAUNDRY_STATUSES = {"clean": "Disponível", "dirty": "Para lavar", "in_laundry": "Lavando"}

FEEDBACK_TYPES = {
    "like": "Gostei",
    "dislike": "Não gostei",
    "too_formal": "Formal demais",
    "too_casual": "Casual demais",
    "too_warm": "Quente demais",
    "too_cold": "Frio demais",
    "not_comfortable": "Não é confortável",
    "worn_recently": "Usei recentemente",
    "not_my_style": "Não é meu estilo",
    "missing_item": "Falta uma peça",
}

CONSENT_PURPOSES = {
    "terms": "Termos de uso",
    "privacy_policy": "Política de privacidade",
    "garment_image_processing": "Processar fotos de roupas (cores, recorte)",
    "color_analysis": "Análise de coloração (amostras de cor do rosto, processadas no aparelho)",
    "ai_text_processing": "Usar o modelo de linguagem para redigir respostas a partir do meu perfil e guarda-roupa",
}
CURRENT_CONSENT_VERSION = "2026-12-20"
