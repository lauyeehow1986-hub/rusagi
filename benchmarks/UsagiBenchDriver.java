import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.io.PrintWriter;
import java.util.ArrayList;
import java.util.List;
import java.util.Vector;

import org.ohdsi.usagi.BerkeleyDbEngine;
import org.ohdsi.usagi.CodeMapping;
import org.ohdsi.usagi.MappingTarget;
import org.ohdsi.usagi.SourceCode;
import org.ohdsi.usagi.UsagiSearchEngine;
import org.ohdsi.usagi.UsagiSearchEngine.ScoredConcept;
import org.ohdsi.usagi.WriteCodeMappingsToFile;
import org.ohdsi.usagi.indexBuilding.BerkeleyDbBuilder;
import org.ohdsi.usagi.indexBuilding.IndexBuildCoordinator;
import org.ohdsi.usagi.indexBuilding.LuceneIndexBuilder;
import org.ohdsi.usagi.ui.Global;

public class UsagiBenchDriver {

    private static List<String> parseCsvLine(String line) {
        List<String> fields = new ArrayList<String>();
        StringBuilder cur = new StringBuilder();
        boolean inQuotes = false;
        for (int i = 0; i < line.length(); i++) {
            char ch = line.charAt(i);
            if (inQuotes) {
                if (ch == '"') {
                    if (i + 1 < line.length() && line.charAt(i + 1) == '"') {
                        cur.append('"');
                        i++;
                    } else {
                        inQuotes = false;
                    }
                } else {
                    cur.append(ch);
                }
            } else {
                if (ch == '"') {
                    inQuotes = true;
                } else if (ch == ',') {
                    fields.add(cur.toString());
                    cur.setLength(0);
                } else {
                    cur.append(ch);
                }
            }
        }
        fields.add(cur.toString());
        return fields;
    }

    private static String csvEscape(String s) {
        if (s == null) return "";
        if (s.contains(",") || s.contains("\"") || s.contains("\n")) {
            return "\"" + s.replace("\"", "\"\"") + "\"";
        }
        return s;
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 3) {
            System.err.println("Usage: UsagiBenchDriver build <vocabDir> <indexDir> | query <indexDir> <queriesCsv> <outPredsCsv> <outUsagiCsv>");
            System.exit(1);
        }
        String mode = args[0];
        if ("build".equals(mode)) {
            String vocabDir = args[1];
            String indexDir = args[2];
            new File(indexDir).mkdirs();
            Global.folder = indexDir;
            IndexBuildCoordinator coord = new IndexBuildCoordinator();
            IndexBuildCoordinator.BuildThread bt = coord.new BuildThread(vocabDir, null, null, null);
            new BerkeleyDbBuilder().buildIndex(vocabDir, null, bt);
            new LuceneIndexBuilder().buildIndex(vocabDir, null, bt);
            System.out.println("Java Usagi index built cleanly in: " + indexDir);
        } else if ("query".equals(mode)) {
            String indexDir = args[1];
            String queriesCsv = args[2];
            String outPredsCsv = args[3];
            String outUsagiCsv = args[4];
            new File(outPredsCsv).getParentFile().mkdirs();
            Global.folder = indexDir;
            Global.dbEngine = new BerkeleyDbEngine(indexDir);
            Global.dbEngine.openForReading();

            UsagiSearchEngine engine = new UsagiSearchEngine(indexDir);
            engine.openIndexForSearching(false);

            BufferedReader br = new BufferedReader(new InputStreamReader(new FileInputStream(queriesCsv), "UTF-8"));
            String headerLine = br.readLine();
            List<String> headers = parseCsvLine(headerLine);
            int idxCode = headers.indexOf("source_code");
            int idxLabel = headers.indexOf("source_label");
            int idxFreq = headers.indexOf("frequency");
            int idxDom = headers.indexOf("domain_hint");

            PrintWriter pw = new PrintWriter(new OutputStreamWriter(new FileOutputStream(outPredsCsv), "UTF-8"));
            pw.println("source_code,rank,concept_id,concept_name,match_score");

            WriteCodeMappingsToFile uWriter = new WriteCodeMappingsToFile(outUsagiCsv);

            String line;
            int nQueries = 0;
            while ((line = br.readLine()) != null) {
                if (line.trim().isEmpty()) continue;
                List<String> cols = parseCsvLine(line);
                String sCode = idxCode < cols.size() ? cols.get(idxCode) : "";
                String sLabel = idxLabel < cols.size() ? cols.get(idxLabel) : "";
                int sFreq = 1;
                try {
                    if (idxFreq >= 0 && idxFreq < cols.size() && !cols.get(idxFreq).isEmpty()) {
                        sFreq = Integer.parseInt(cols.get(idxFreq));
                    }
                } catch (Exception ignored) {}
                String dHint = (idxDom >= 0 && idxDom < cols.size()) ? cols.get(idxDom).trim() : "";
                Vector<String> domFilter = null;
                if (!dHint.isEmpty()) {
                    domFilter = new Vector<String>();
                    domFilter.add(dHint);
                }

                List<ScoredConcept> hits = engine.search(sLabel, true, null, domFilter, null, null, true, true);
                int maxK = Math.min(5, hits.size());
                for (int r = 0; r < maxK; r++) {
                    ScoredConcept sc = hits.get(r);
                    pw.println(
                        csvEscape(sCode) + "," +
                        (r + 1) + "," +
                        sc.concept.conceptId + "," +
                        csvEscape(sc.concept.conceptName) + "," +
                        sc.matchScore
                    );
                }

                SourceCode src = new SourceCode();
                src.sourceCode = sCode;
                src.sourceName = sLabel;
                src.sourceFrequency = sFreq;
                CodeMapping cm = new CodeMapping(src);
                if (!hits.isEmpty()) {
                    ScoredConcept top = hits.get(0);
                    cm.setMatchScore(top.matchScore);
                    cm.setStatus(CodeMapping.MappingStatus.AUTO_MAPPED);
                    cm.setEquivalence(CodeMapping.Equivalence.UNREVIEWED);
                    cm.getTargetConcepts().add(new MappingTarget(top.concept, "UsagiBenchDriver"));
                } else {
                    cm.setMatchScore(0.0);
                    cm.setStatus(CodeMapping.MappingStatus.UNCHECKED);
                    cm.setEquivalence(CodeMapping.Equivalence.UNMATCHED);
                }
                uWriter.write(cm);
                nQueries++;
            }
            uWriter.close();
            pw.close();
            br.close();
            engine.close();
            Global.dbEngine.shutdown();
            System.out.println("Java Usagi queried " + nQueries + " terms.");
        } else {
            System.err.println("Unknown mode: " + mode);
            System.exit(1);
        }
    }
}
