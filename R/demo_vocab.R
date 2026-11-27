#' Built-in Mini OMOP Vocabulary for Offline Testing and Vignettes
#'
#' @description
#' Returns a compact, self-contained Observational Medical Outcomes Partnership
#' ('OMOP') Common Data Model ('CDM') vocabulary list (`concept`,
#' `concept_synonym`, `concept_relationship`) covering conditions, drugs,
#' measurements, procedures, visits, genders, units, non-standard source codes
#' with `"Maps to"` targets, and sample deprecated/upgraded concepts for
#' vocabulary drift auditing.
#'
#' @return A named `list` with three data frames: `concept`,
#'   `concept_synonym`, and `concept_relationship`.
#' @export
#'
#' @examples
#' vocab <- usg_demo_vocab()
#' names(vocab)
#' nrow(vocab$concept)
usg_demo_vocab <- function() {
  add_concept <- function(id, name, domain, vocab, cclass, std, code, invalid = "") {
    data.frame(
      concept_id = as.integer(id),
      concept_name = as.character(name),
      domain_id = as.character(domain),
      vocabulary_id = as.character(vocab),
      concept_class_id = as.character(cclass),
      standard_concept = as.character(std),
      concept_code = as.character(code),
      valid_start_date = "1970-01-01",
      valid_end_date = if (nzchar(invalid)) "2024-01-01" else "2099-12-31",
      invalid_reason = as.character(invalid),
      stringsAsFactors = FALSE
    )
  }

  rows <- list(
    # Standard SNOMED Conditions
    add_concept(320128L, "Essential hypertension", "Condition", "SNOMED", "Clinical Finding", "S", "59621000"),
    add_concept(201826L, "Type 2 diabetes mellitus", "Condition", "SNOMED", "Clinical Finding", "S", "44054006"),
    add_concept(201254L, "Type 1 diabetes mellitus", "Condition", "SNOMED", "Clinical Finding", "S", "46635009"),
    add_concept(46271022L, "Chronic kidney disease", "Condition", "SNOMED", "Clinical Finding", "S", "709044004"),
    add_concept(197320L, "Acute renal failure syndrome", "Condition", "SNOMED", "Clinical Finding", "S", "14669001"),
    add_concept(313217L, "Atrial fibrillation", "Condition", "SNOMED", "Clinical Finding", "S", "49436004"),
    add_concept(4329847L, "Acute myocardial infarction", "Condition", "SNOMED", "Clinical Finding", "S", "57054005"),
    add_concept(317009L, "Asthma", "Condition", "SNOMED", "Clinical Finding", "S", "195967001"),
    add_concept(255573L, "Chronic obstructive lung disease", "Condition", "SNOMED", "Clinical Finding", "S", "13645005"),
    add_concept(81902L, "Urinary tract infectious disease", "Condition", "SNOMED", "Clinical Finding", "S", "68566005"),
    add_concept(316139L, "Heart failure", "Condition", "SNOMED", "Clinical Finding", "S", "84114007"),
    add_concept(433595L, "Edema", "Condition", "SNOMED", "Clinical Finding", "S", "267038008"),
    add_concept(439777L, "Anemia", "Condition", "SNOMED", "Clinical Finding", "S", "271737000"),
    add_concept(312437L, "Dyspnea", "Condition", "SNOMED", "Clinical Finding", "S", "267036007"),
    add_concept(255848L, "Pneumonia", "Condition", "SNOMED", "Clinical Finding", "S", "233604007"),
    add_concept(318800L, "Gastroesophageal reflux disease", "Condition", "SNOMED", "Clinical Finding", "S", "235595009"),
    add_concept(432867L, "Hyperlipidemia", "Condition", "SNOMED", "Clinical Finding", "S", "55822004"),
    add_concept(437663L, "Fever", "Condition", "SNOMED", "Clinical Finding", "S", "386661006"),
    add_concept(254761L, "Cough", "Condition", "SNOMED", "Clinical Finding", "S", "49727002"),
    add_concept(77670L, "Chest pain", "Condition", "SNOMED", "Clinical Finding", "S", "29857009"),
    add_concept(140168L, "Hypothyroidism", "Condition", "SNOMED", "Clinical Finding", "S", "40930008"),
    add_concept(440383L, "Depressive disorder", "Condition", "SNOMED", "Clinical Finding", "S", "35489007"),
    add_concept(441542L, "Anxiety disorder", "Condition", "SNOMED", "Clinical Finding", "S", "197480006"),
    add_concept(433736L, "Obesity", "Condition", "SNOMED", "Clinical Finding", "S", "414916001"),
    add_concept(4014295L, "Cerebral infarction", "Condition", "SNOMED", "Clinical Finding", "S", "432504007"),
    add_concept(132797L, "Sepsis", "Condition", "SNOMED", "Clinical Finding", "S", "91302008"),
    add_concept(321318L, "Angina pectoris", "Condition", "SNOMED", "Clinical Finding", "S", "194828000"),
    add_concept(436659L, "Iron deficiency anemia", "Condition", "SNOMED", "Clinical Finding", "S", "87522002"),
    add_concept(196523L, "Diarrhea", "Condition", "SNOMED", "Clinical Finding", "S", "62315008"),
    add_concept(75860L, "Constipation", "Condition", "SNOMED", "Clinical Finding", "S", "14760008"),

    # Non-standard ICD10CM / ICD10AM Conditions with Maps to links
    add_concept(45591027L, "Essential (primary) hypertension", "Condition", "ICD10CM", "4-char billing code", "", "I10"),
    add_concept(45557113L, "Type 2 diabetes mellitus without complications", "Condition", "ICD10CM", "4-char billing code", "", "E11.9"),
    add_concept(45596199L, "Chronic kidney disease, unspecified", "Condition", "ICD10CM", "4-char billing code", "", "N18.9"),
    add_concept(35207668L, "Unspecified asthma, uncomplicated", "Condition", "ICD10CM", "6-char billing code", "", "J45.909"),
    add_concept(45547625L, "Hyperlipidemia, unspecified", "Condition", "ICD10CM", "4-char billing code", "", "E78.5"),
    add_concept(1567200L, "Edema, unspecified", "Condition", "ICD10CM", "4-char billing code", "", "R60.9"),
    add_concept(45533019L, "Anemia, unspecified", "Condition", "ICD10CM", "4-char billing code", "", "D64.9"),
    add_concept(45605401L, "Essential (primary) hypertension", "Condition", "ICD10AM", "4-char billing code", "", "I10-AM"),
    add_concept(45605402L, "Oedema, unspecified", "Condition", "ICD10AM", "4-char billing code", "", "R60.9-AM"),

    # Standard RxNorm Drugs
    add_concept(1125315L, "Acetaminophen", "Drug", "RxNorm", "Ingredient", "S", "161"),
    add_concept(1343916L, "Epinephrine", "Drug", "RxNorm", "Ingredient", "S", "3992"),
    add_concept(19010482L, "Norepinephrine", "Drug", "RxNorm", "Ingredient", "S", "7512"),
    add_concept(1154343L, "Albuterol", "Drug", "RxNorm", "Ingredient", "S", "435"),
    add_concept(956874L, "Furosemide", "Drug", "RxNorm", "Ingredient", "S", "4603"),
    add_concept(1307046L, "Lidocaine", "Drug", "RxNorm", "Ingredient", "S", "6387"),
    add_concept(1361711L, "Nitroglycerin", "Drug", "RxNorm", "Ingredient", "S", "4917"),
    add_concept(1503297L, "Metformin", "Drug", "RxNorm", "Ingredient", "S", "6809"),
    add_concept(1332418L, "Amlodipine", "Drug", "RxNorm", "Ingredient", "S", "17767"),
    add_concept(1545958L, "Atorvastatin", "Drug", "RxNorm", "Ingredient", "S", "83367"),
    add_concept(1713332L, "Amoxicillin", "Drug", "RxNorm", "Ingredient", "S", "723"),
    add_concept(923645L, "Omeprazole", "Drug", "RxNorm", "Ingredient", "S", "7646"),
    add_concept(1502905L, "Insulin glargine", "Drug", "RxNorm", "Ingredient", "S", "274783"),
    add_concept(1112807L, "Aspirin", "Drug", "RxNorm", "Ingredient", "S", "1191"),
    add_concept(1308216L, "Lisinopril", "Drug", "RxNorm", "Ingredient", "S", "29046"),
    add_concept(1353766L, "Propranolol", "Drug", "RxNorm", "Ingredient", "S", "8787"),
    add_concept(1301025L, "Heparin", "Drug", "RxNorm", "Ingredient", "S", "5224"),
    add_concept(1310149L, "Warfarin", "Drug", "RxNorm", "Ingredient", "S", "11289"),
    add_concept(1551860L, "Prednisolone", "Drug", "RxNorm", "Ingredient", "S", "8638"),
    add_concept(1777087L, "Ciprofloxacin", "Drug", "RxNorm", "Ingredient", "S", "2551"),
    add_concept(1539403L, "Simvastatin", "Drug", "RxNorm", "Ingredient", "S", "36567"),
    add_concept(1338512L, "Carvedilol", "Drug", "RxNorm", "Ingredient", "S", "20352"),
    add_concept(1118084L, "Celecoxib", "Drug", "RxNorm", "Ingredient", "S", "140587"),
    add_concept(1151789L, "Loratadine", "Drug", "RxNorm", "Ingredient", "S", "28889"),
    add_concept(1734104L, "Azithromycin", "Drug", "RxNorm", "Ingredient", "S", "18631"),
    add_concept(986417L, "Spironolactone", "Drug", "RxNorm", "Ingredient", "S", "9997"),
    add_concept(1322184L, "Clopidogrel", "Drug", "RxNorm", "Ingredient", "S", "32968"),
    add_concept(1518254L, "Dexamethasone", "Drug", "RxNorm", "Ingredient", "S", "3264"),

    # Non-standard ATC / regional SMST Drug concepts with Maps to links
    add_concept(21604254L, "paracetamol", "Drug", "ATC", "ATC 5th", "", "N02BE01"),
    add_concept(21603248L, "salbutamol", "Drug", "ATC", "ATC 5th", "", "R03AC02"),
    add_concept(21601461L, "furosemide", "Drug", "ATC", "ATC 5th", "", "C03CA01"),
    add_concept(90001001L, "Paracetamol 500 MG Oral Tablet", "Drug", "SMST", "Clinical Drug", "", "SMST-PARA-500"),

    # Standard LOINC Measurements
    add_concept(3004410L, "Hemoglobin A1c/Hemoglobin.total in Blood", "Measurement", "LOINC", "Lab Test", "S", "4548-4"),
    add_concept(3000963L, "Hemoglobin [Mass/volume] in Blood", "Measurement", "LOINC", "Lab Test", "S", "718-7"),
    add_concept(3000905L, "Leukocytes [#/volume] in Blood by Automated count", "Measurement", "LOINC", "Lab Test", "S", "6690-2"),
    add_concept(3016723L, "Creatinine [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "2160-0"),
    add_concept(3020460L, "C reactive protein [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "1988-5"),
    add_concept(3004249L, "Systolic blood pressure", "Measurement", "LOINC", "Clinical Observation", "S", "8480-6"),
    add_concept(3012888L, "Diastolic blood pressure", "Measurement", "LOINC", "Clinical Observation", "S", "8462-4"),
    add_concept(3023103L, "Potassium [Moles/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "2823-3"),
    add_concept(3019550L, "Sodium [Moles/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "2951-2"),
    add_concept(3004501L, "Glucose [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "2345-7"),
    add_concept(3027018L, "Heart rate", "Measurement", "LOINC", "Clinical Observation", "S", "8867-4"),
    add_concept(3020891L, "Body temperature", "Measurement", "LOINC", "Clinical Observation", "S", "8310-5"),
    add_concept(3025315L, "Body weight", "Measurement", "LOINC", "Clinical Observation", "S", "29463-7"),
    add_concept(3036277L, "Body height", "Measurement", "LOINC", "Clinical Observation", "S", "8302-2"),
    add_concept(3024128L, "Bilirubin.total [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "1975-2"),
    add_concept(3006923L, "Alanine aminotransferase [Enzymatic activity/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "1742-6"),
    add_concept(3013721L, "Aspartate aminotransferase [Enzymatic activity/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "1920-8"),
    add_concept(3022192L, "Triglyceride [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "2571-8"),
    add_concept(3007070L, "Cholesterol in HDL [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "2085-9"),
    add_concept(3028437L, "Cholesterol in LDL [Mass/volume] in Serum or Plasma", "Measurement", "LOINC", "Lab Test", "S", "18262-6"),

    # Standard SNOMED Procedures
    add_concept(4058286L, "Plain chest X-ray", "Procedure", "SNOMED", "Procedure", "S", "399208008"),
    add_concept(4065279L, "Electrocardiographic procedure", "Procedure", "SNOMED", "Procedure", "S", "29303009"),
    add_concept(4094856L, "Appendectomy", "Procedure", "SNOMED", "Procedure", "S", "80146002"),
    add_concept(4108832L, "Coronary angiography", "Procedure", "SNOMED", "Procedure", "S", "33367005"),
    add_concept(4141651L, "Hemodialysis", "Procedure", "SNOMED", "Procedure", "S", "302497006"),
    add_concept(4181730L, "Echocardiography", "Procedure", "SNOMED", "Procedure", "S", "40701008"),
    add_concept(4032404L, "Upper gastrointestinal endoscopy", "Procedure", "SNOMED", "Procedure", "S", "423827005"),
    add_concept(4301351L, "Magnetic resonance imaging", "Procedure", "SNOMED", "Procedure", "S", "113091000"),
    add_concept(4300757L, "Computed tomography", "Procedure", "SNOMED", "Procedure", "S", "77477000"),

    # Visits, Genders, UCUM Units
    add_concept(9201L, "Inpatient Visit", "Visit", "Visit", "Visit", "S", "IP"),
    add_concept(9202L, "Outpatient Visit", "Visit", "Visit", "Visit", "S", "OP"),
    add_concept(9203L, "Emergency Room Visit", "Visit", "Visit", "Visit", "S", "ER"),
    add_concept(8507L, "MALE", "Gender", "Gender", "Gender", "S", "M"),
    add_concept(8532L, "FEMALE", "Gender", "Gender", "Gender", "S", "F"),
    add_concept(8840L, "milligram per deciliter", "Unit", "UCUM", "Unit", "S", "mg/dL"),
    add_concept(8753L, "millimole per liter", "Unit", "UCUM", "Unit", "S", "mmol/L"),
    add_concept(8876L, "millimeter mercury column", "Unit", "UCUM", "Unit", "S", "mm[Hg]"),
    add_concept(8554L, "percent", "Unit", "UCUM", "Unit", "S", "%"),

    # Deprecated & Upgraded concepts for drift detection
    add_concept(9900001L, "Type II diabetes mellitus legacy", "Condition", "SNOMED", "Clinical Finding", "", "LEG-T2DM", invalid = "D"),
    add_concept(9900002L, "Acute renal failure legacy", "Condition", "SNOMED", "Clinical Finding", "", "LEG-ARF", invalid = "U"),
    add_concept(9900003L, "Obsolete paracetamol syrup code", "Drug", "RxNorm", "Clinical Drug", "", "LEG-PARA-SYR", invalid = "D")
  )
  concept <- do.call(rbind, rows)
  rownames(concept) <- NULL

  concept_synonym <- data.frame(
    concept_id = as.integer(c(
      320128L, 201826L, 255573L, 81902L, 316139L, 312437L,
      4058286L, 4065279L, 3000905L, 3004410L, 4014295L, 132797L
    )),
    concept_synonym_name = c(
      "Primary hypertension",
      "Adult-onset diabetes mellitus",
      "Chronic obstructive pulmonary disease",
      "Urinary tract infection",
      "Congestive heart failure",
      "Shortness of breath",
      "Chest X-ray",
      "Electrocardiogram",
      "Complete blood count",
      "Glycated hemoglobin A1c",
      "Ischemic stroke",
      "Septicemia"
    ),
    language_concept_id = rep(4180186L, 12L),
    stringsAsFactors = FALSE
  )

  concept_relationship <- data.frame(
    concept_id_1 = as.integer(c(
      45591027L, 45557113L, 45596199L, 35207668L, 45547625L, 1567200L,
      45533019L, 45605401L, 45605402L, 21604254L, 21603248L, 21601461L,
      90001001L, 9900001L, 9900002L
    )),
    concept_id_2 = as.integer(c(
      320128L, 201826L, 46271022L, 317009L, 432867L, 433595L,
      439777L, 320128L, 433595L, 1125315L, 1154343L, 956874L,
      1125315L, 201826L, 197320L
    )),
    relationship_id = rep("Maps to", 15L),
    valid_start_date = rep("1970-01-01", 15L),
    valid_end_date = rep("2099-12-31", 15L),
    invalid_reason = rep("", 15L),
    stringsAsFactors = FALSE
  )

  list(
    concept = concept,
    concept_synonym = concept_synonym,
    concept_relationship = concept_relationship
  )
}
