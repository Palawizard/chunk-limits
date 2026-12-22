package fr.palawi.chunklimits.mc;

import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.OwnableEntity;
import net.minecraft.world.entity.monster.Vex;

/** Owners of tamed mobs (RULE-02); one copy per version that changes how the game holds them. */
final class Owners {
    private Owners() {}

    /** Whether a player owns the entity, online or not; from 26.2 a vex has an owner too, its evoker. */
    static boolean owned(Entity entity) {
        return entity instanceof OwnableEntity owned && !(entity instanceof Vex) && owned.getOwnerReference() != null;
    }
}
