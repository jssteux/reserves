package fr.amo.reserves.repository;

import fr.amo.reserves.domain.Reserve;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;

public interface ReserveRepository extends JpaRepository<Reserve, Long> {
    @EntityGraph(attributePaths = {"lot", "entreprise"})
    List<Reserve> findByOperationIdOrderByNumeroAsc(Long operationId);

    java.util.Optional<Reserve> findByUuid(String uuid);

    @EntityGraph(attributePaths = {"lot", "entreprise"})
    List<Reserve> findByOperationIdAndDateModificationAfterOrderByNumeroAsc(Long operationId, java.time.Instant depuis);

    @Query("select coalesce(max(r.numero), 0) from Reserve r where r.operation.id = :operationId")
    int maxNumero(Long operationId);
}
