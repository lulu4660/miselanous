// Same rule as the JS game: paint 0 is the car's own livery, the others cycle through LIVERIES.
import { VEHICLES, VEHICLE_ORDER, LIVERIES } from '../../../hors-piste/src/vehicles.js';
export const liveryFor = (id, k) => (k === 0 ? VEHICLES[id].livery : LIVERIES[(k - 1 + VEHICLE_ORDER.indexOf(id)) % LIVERIES.length]);
