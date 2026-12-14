package fr.amo.reserves.config;

import fr.amo.reserves.domain.*;
import fr.amo.reserves.repository.*;
import fr.amo.reserves.service.ReserveService;
import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.HashMap;
import java.util.Map;

/** Jeu de données de démonstration, chargé au premier démarrage si la base est vide. */
@Component
@ConditionalOnProperty(name = "reserves.demo-data", havingValue = "true")
public class DemoData implements CommandLineRunner {
    private final OperationRepository operations;
    private final EntrepriseRepository entreprises;
    private final LotRepository lots;
    private final ReserveService service;
    private final PlanRepository plans;

    public DemoData(OperationRepository operations, EntrepriseRepository entreprises,
                    LotRepository lots, ReserveService service, PlanRepository plans) {
        this.plans = plans;
        this.operations = operations;
        this.entreprises = entreprises;
        this.lots = lots;
        this.service = service;
    }

    @Override
    @Transactional
    public void run(String... args) {
        if (operations.count() > 0) {
            return;
        }
        LocalDate today = LocalDate.now();

        Map<String, Entreprise> ents = new HashMap<>();
        for (String[] e : new String[][]{
                {"GO", "Bâtir Ouest SAS", "M. Leroy", "chantier@batir-ouest.fr"},
                {"MEN", "Menuiseries Atlantique", "Mme Garnier", "contact@menuiseries-atlantique.fr"},
                {"PLB", "Hydro Confort", "M. Benali", "sav@hydroconfort.fr"},
                {"ELE", "Élec Services 44", "M. Petit", "travaux@elec44.fr"},
                {"PEI", "Couleurs & Finitions", "Mme Roux", "planning@couleurs-finitions.fr"}}) {
            Entreprise ent = new Entreprise();
            ent.setRaisonSociale(e[1]);
            ent.setContact(e[2]);
            ent.setEmail(e[3]);
            ents.put(e[0], entreprises.save(ent));
        }

        Operation op = new Operation();
        op.setNom("Résidence Les Jardins de l'Erdre");
        op.setAdresse("12 quai de Versailles, 44000 Nantes");
        op.setMaitreOuvrage("SCCV Erdre Habitat");
        op.setDateReception(today.minusDays(20));
        op = operations.save(op);

        Map<String, Lot> l = new HashMap<>();
        l.put("GO", lot(op, "02", "Gros œuvre", ents.get("GO")));
        l.put("MEN", lot(op, "05", "Menuiseries extérieures", ents.get("MEN")));
        l.put("PLB", lot(op, "08", "Plomberie - sanitaires", ents.get("PLB")));
        l.put("ELE", lot(op, "09", "Électricité", ents.get("ELE")));
        l.put("PEI", lot(op, "11", "Peinture", ents.get("PEI")));

        Object[][] reserves = {
                {"PEI", "Reprise peinture plafond, trace d'humidité", "A", "R+1", "A12", "Séjour", Gravite.MINEURE, Phase.OPR, -5, StatutReserve.EN_COURS},
                {"MEN", "Fenêtre chambre : fermeture difficile, réglage à reprendre", "A", "R+1", "A12", "Chambre 1", Gravite.MAJEURE, Phase.OPR, 10, StatutReserve.OUVERTE},
                {"PLB", "Fuite sous évier cuisine", "A", "R+2", "A21", "Cuisine", Gravite.BLOQUANTE, Phase.RECEPTION, -2, StatutReserve.OUVERTE},
                {"ELE", "Prise non alimentée côté lit", "A", "R+2", "A21", "Chambre 2", Gravite.MAJEURE, Phase.RECEPTION, 15, StatutReserve.LEVEE},
                {"GO", "Fissure en sous-face de balcon", "B", "R+3", "B31", "Balcon", Gravite.MAJEURE, Phase.RECEPTION, 25, StatutReserve.OUVERTE},
                {"PEI", "Rayure sur porte palière", "B", "RDC", "Hall", "Parties communes", Gravite.MINEURE, Phase.RECEPTION, -10, StatutReserve.VALIDEE},
                {"PLB", "Chasse d'eau qui coule en continu", "B", "R+1", "B12", "WC", Gravite.MINEURE, Phase.RECEPTION, 5, StatutReserve.REFUSEE},
                {"ELE", "Éclairage parking niveau -1 défaillant", "B", "R-1", "Parking", "Allée centrale", Gravite.MAJEURE, Phase.OPR, -8, StatutReserve.OUVERTE},
                {"MEN", "Volet roulant bloqué", "A", "RDC", "A02", "Séjour", Gravite.MAJEURE, Phase.GPA, 30, StatutReserve.OUVERTE},
                {"PEI", "Plinthe décollée derrière la porte", "A", "R+1", "A11", "Entrée", Gravite.MINEURE, Phase.OPR, 12, StatutReserve.LEVEE},
                {"ELE", "Interrupteur va-et-vient inversé", "A", "R+1", "A11", "Séjour", Gravite.MINEURE, Phase.OPR, -3, StatutReserve.OUVERTE},
                {"PLB", "Robinet de machine à laver manquant", "A", "R+2", "A22", "Cuisine", Gravite.MAJEURE, Phase.RECEPTION, 20, StatutReserve.EN_COURS},
                {"MEN", "Joint de porte-fenêtre arraché", "A", "R+2", "A22", "Séjour", Gravite.MINEURE, Phase.RECEPTION, 20, StatutReserve.VALIDEE},
                {"PEI", "Traces de rouleau sur mur", "B", "R+1", "B11", "Chambre 1", Gravite.MINEURE, Phase.RECEPTION, 10, StatutReserve.OUVERTE},
        };
        Map<String, PlanDeDemo> dessins = new HashMap<>();
        Map<String, Plan> plansParNiveau = new HashMap<>();
        for (String[] p : new String[][]{{"A", "R+1", "A11", "A12"}, {"A", "R+2", "A21", "A22"}, {"B", "R+1", "B11", "B12"}}) {
            PlanDeDemo dessin = new PlanDeDemo("Bâtiment " + p[0] + " - " + p[1], p[2], p[3]);
            Plan plan = new Plan();
            plan.setOperation(op);
            plan.setNom("Bât. " + p[0] + " " + p[1]);
            plan.setBatiment(p[0]);
            plan.setNiveau(p[1]);
            plan.setContentType("image/png");
            plan.setLargeur(PlanDeDemo.LARGEUR);
            plan.setHauteur(PlanDeDemo.HAUTEUR);
            plan.setContenu(dessin.png);
            plansParNiveau.put(p[0] + p[1], plans.save(plan));
            dessins.put(p[0] + p[1], dessin);
        }

        int i = 0;
        for (Object[] r : reserves) {
            Lot lot = l.get((String) r[0]);
            String niveau = (String) r[2] + r[3];
            String piece = r[4] + " " + r[5];
            ReserveService.Emplacement emplacement = null;
            if (dessins.containsKey(niveau) && dessins.get(niveau).pieces.containsKey(piece)) {
                double[] pos = dessins.get(niveau).position(piece, (i % 3) - 1, ((i / 3) % 3) - 1);
                emplacement = new ReserveService.Emplacement(plansParNiveau.get(niveau).getId(), pos[0], pos[1]);
            }
            i++;
            Reserve res = service.creer(op.getId(), (String) r[1], lot.getId(), null,
                    new Localisation((String) r[2], (String) r[3], (String) r[4], (String) r[5]),
                    (Gravite) r[6], (Phase) r[7], today.plusDays((Integer) r[8]), emplacement, "AMO");
            avancer(res.getId(), (StatutReserve) r[9]);
        }

        Operation op2 = new Operation();
        op2.setNom("Groupe scolaire Les Tilleuls");
        op2.setAdresse("3 rue des Écoles, 44300 Nantes");
        op2.setMaitreOuvrage("Ville de Nantes");
        op2 = operations.save(op2);
        Lot go2 = lot(op2, "02", "Gros œuvre", ents.get("GO"));
        Lot pei2 = lot(op2, "11", "Peinture", ents.get("PEI"));
        service.creer(op2.getId(), "Joint de dilatation non traité préau", go2.getId(), null,
                new Localisation("Préau", "RDC", null, null), Gravite.MAJEURE, Phase.OPR, today.plusDays(20), null, "AMO");
        service.creer(op2.getId(), "Teinte non conforme salle 4", pei2.getId(), null,
                new Localisation("Bât. élémentaire", "R+1", "Salle 4", null), Gravite.MINEURE, Phase.OPR, today.plusDays(20), null, "AMO");
    }

    private Lot lot(Operation op, String numero, String nom, Entreprise e) {
        Lot lot = new Lot();
        lot.setOperation(op);
        lot.setNumero(numero);
        lot.setNom(nom);
        lot.setEntreprise(e);
        return lots.save(lot);
    }

    private void avancer(Long id, StatutReserve cible) {
        switch (cible) {
            case EN_COURS -> service.transition(id, ActionReserve.DEMARRER, "Entreprise", "Intervention planifiée");
            case LEVEE -> service.transition(id, ActionReserve.LEVER, "Entreprise", "Travaux réalisés");
            case VALIDEE -> {
                service.transition(id, ActionReserve.LEVER, "Entreprise", "Reprise effectuée");
                service.transition(id, ActionReserve.VALIDER, "AMO", "Contrôlé sur place");
            }
            case REFUSEE -> {
                service.transition(id, ActionReserve.LEVER, "Entreprise", "Mécanisme changé");
                service.transition(id, ActionReserve.REFUSER, "AMO", "Fuite toujours présente lors de la visite");
            }
            default -> {
            }
        }
    }
}
