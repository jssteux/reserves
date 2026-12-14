package fr.amo.reserves.web;

import fr.amo.reserves.domain.*;
import fr.amo.reserves.repository.*;
import fr.amo.reserves.service.NotFoundException;
import fr.amo.reserves.service.PvPdfService;
import fr.amo.reserves.web.Dtos.*;
import jakarta.validation.Valid;
import org.springframework.http.*;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api")
@Transactional
public class PvController {
    private final PvReceptionRepository pvs;
    private final OperationRepository operations;
    private final LotRepository lots;
    private final ReserveRepository reserves;
    private final PvPdfService pdf;

    public PvController(PvReceptionRepository pvs, OperationRepository operations, LotRepository lots,
                        ReserveRepository reserves, PvPdfService pdf) {
        this.pvs = pvs;
        this.operations = operations;
        this.lots = lots;
        this.reserves = reserves;
        this.pdf = pdf;
    }

    @GetMapping("/operations/{operationId}/pv")
    @Transactional(readOnly = true)
    public List<PvDto> lister(@PathVariable Long operationId) {
        return pvs.findByOperationIdOrderByDateReceptionDesc(operationId).stream().map(Mapper::pv).toList();
    }

    /**
     * Établit un PV de réception : y sont rattachées toutes les réserves non soldées
     * des phases OPR et réception (pour le lot choisi, ou tous lots).
     */
    @PostMapping("/operations/{operationId}/pv")
    @ResponseStatus(HttpStatus.CREATED)
    public PvDto creer(@PathVariable Long operationId, @Valid @RequestBody PvInput in) {
        Operation op = operations.findById(operationId)
                .orElseThrow(() -> new NotFoundException("Opération", operationId));
        PvReception pv = new PvReception();
        pv.setOperation(op);
        pv.setDateReception(in.dateReception());
        pv.setObservations(in.observations());
        pv.setDelaiLeveeJours(in.delaiLeveeJours());
        pv.setAvecPhotos(in.avecPhotos() == null || in.avecPhotos());
        if (in.lotId() != null) {
            pv.setLot(lots.findById(in.lotId()).orElseThrow(() -> new NotFoundException("Lot", in.lotId())));
        }
        pv.setReserves(reserves.findByOperationIdOrderByNumeroAsc(operationId).stream()
                .filter(r -> r.getPhase() != Phase.GPA)
                .filter(r -> !r.getStatut().estSoldee())
                .filter(r -> in.lotId() == null || r.getLot().getId().equals(in.lotId()))
                .toList());
        if (op.getDateReception() == null) {
            op.setDateReception(in.dateReception());
        }
        return Mapper.pv(pvs.save(pv));
    }

    @GetMapping("/pv/{id}/pdf")
    @Transactional(readOnly = true)
    public ResponseEntity<byte[]> pdf(@PathVariable Long id) {
        PvReception pv = pvs.findById(id).orElseThrow(() -> new NotFoundException("PV", id));
        return ResponseEntity.ok()
                .contentType(MediaType.APPLICATION_PDF)
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        ContentDisposition.inline().filename("PV-reception-" + id + ".pdf").build().toString())
                .body(pdf.generer(pv));
    }
}
