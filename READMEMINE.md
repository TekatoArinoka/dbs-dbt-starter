1. Základní údaje
Řešitel: Daniel Sebastian Špalek
ClickHouse login: spalek_daniel_sebastian
Databáze v ClickHouse: spalek_daniel_sebastian_capstone_raw
Název datasetu: Kriminalita v Los Angeles 2020-2024
Odkaz na zdroj dat: https://catalog.data.gov/dataset/crime-data-from-2020-to-present
Formát zdrojových souborů: CSV

2. Granularita, tabulky a rozsah dat
1 řádek: Jeden evidovaný případ kriminality v LA
Přehled vytvořených tabulek v databázi:
crime - hlavní tabulka s údaji o jednotlivých případech kriminality | ORDER BY: (area_id, date_occurred, dr_no) | počet řádků: 1 004 894
Časový rozsah dat: 2020-01-01 - 2024-12-30
Úplnost datasetu / případný výřez a vynechané sloupce: celý dataset bez omezení
Vynechané sloupce: žádné

3. Návrh hlavní tabulky v ClickHouse (DDL)
Název hlavní tabulky: crime
Engine: MergeTree()
Volba klíčových datových typů:
Časové sloupce: date_reported Date, date_occurred Date – pro analýzu podle data nahlášení a data výskytu; čas v rámci dne se neukládá.
Kategorie (LowCardinality): area_name, crime_description, premise_description, status jako LowCardinality(String) – hodnoty se opakují, proto je vhodné slovníkové kódování.
Metriky: victim_age Int16 pro věk oběti; area_id UInt8 pro identifikátor oblasti; crime_code a premise_code UInt32 pro číselné kódy. Hlavní metrikou je počet případů (count()).
Ošetření NULL / Nullable: Při importu se číselné hodnoty převádějí pomocí toUInt8OrZero, toUInt32OrZero a toInt16OrZero. Prázdné nebo neplatné číselné hodnoty se tak nahradí nulou. V tabulce není použit Nullable; u věku proto nelze odlišit chybějící hodnotu od skutečné nuly.
Klíč ORDER BY: (area_id, date_occurred, dr_no)
Zdůvodnění: area_id je první kvůli analýzám podle oblastí, date_occurred umožňuje efektivněji filtrovat časové intervaly v rámci oblasti a dr_no určuje pořadí jednotlivých případů se stejnou oblastí a datem.
Klíč PARTITION BY: Vynecháno
Zdůvodnění: Pro tento objem dat není samostatné dělení na partition nutné. Vynechání zjednodušuje správu tabulky a řazení podle oblasti a data zůstává zachováno.

4. Kontrola importu (výsledky dotazů)
Časový rozsah v databázi (min / max): od 2020-01-01 do 2024-12-30
Kontrolní součet hlavní metriky (round(sum(...), 2)): total_records = 1 004 894
Kontrola úplnosti a absence duplicit: Zdrojové CSV obsahuje 1 004 894 řádků a stejný počet unikátních DR_NO. Pro potvrzení úplnosti importu musí mít tabulka crime stejný počet řádků i unikátních dr_no.

5. Analytické SQL dotazy (Window funkce)
Ke každému dotazu napište, co zjišťuje, a 1 konkrétní výsledek z vašich dat:

1. 3 typy nejčetnějších trestných činů v každé oblasti
2. O kolik procent se měsíc od měsíce změnil počet činů
3. Kumulativní počet činů a tříměsíční klouzavý průměr