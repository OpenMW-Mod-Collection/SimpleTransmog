---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field, duplicate-set-field
---@omw-context player|menu

-- Standalone sortable/filterable column list view built on UIToolkit.
-- No SimpleTransmog state, l10n, settings, or item rules live here; callers
-- supply labels, row data, renderers, and optional action elements.

local async = require("openmw.async")
local core = require("openmw.core")
local I = require("openmw.interfaces")
local ui = require("openmw.ui")
local util = require("openmw.util")
local widgets = require("scripts.SimpleTransmog.ui.templates.widgets")

local v2 = util.vector2

local NORMAL_TEXT_COLOR = I.MWUI.templates.textNormal.props.textColor
local SORT_ICON_COLOR = util.color.rgb(1, 0.8, 0.2)
local SORT_ICON_SIZE = 16
local SORT_ICON_GAP = 4
local SORT_ASC_TEXTURE = ui.texture { path = "icons/UIToolkit/sort_asc.dds" }
local SORT_DESC_TEXTURE = ui.texture { path = "icons/UIToolkit/sort_desc.dds" }
local SORT_DEFAULT_TEXTURE = ui.texture { path = "icons/UIToolkit/sort_default.dds" }

local function gmstColor(name, fallback)
    local value = core.getGMST(name)
    return value and util.color.commaString(value) or fallback
end

local HOVER_TEXT_COLOR = gmstColor("FontColor_color_normal_over", NORMAL_TEXT_COLOR)
local PRESSED_TEXT_COLOR = gmstColor("FontColor_color_normal_pressed", HOVER_TEXT_COLOR)
local SELECTED_TEXT_COLOR = gmstColor("FontColor_color_link", NORMAL_TEXT_COLOR)
local SELECTED_HOVER_TEXT_COLOR = gmstColor("FontColor_color_link_over", HOVER_TEXT_COLOR)
local SELECTED_PRESSED_TEXT_COLOR = gmstColor("FontColor_color_link_pressed", PRESSED_TEXT_COLOR)

local function getColumnItem()
    return require("scripts.UIToolkit.components.list_items.column_item")
end

local function asContent(value)
    if not value then return ui.content {} end
    if value.add then return value end
    return ui.content { value }
end

local ItemList = {}

---Creates a complete built-in layout content tree containing a header, list,
---filter field, and any caller-supplied action elements.
---
---Columns are ordered. Each column may provide:
---`id`, `label`, `width`, `sortKey`, `render`, `update`, `arg`, `auto`,
---`listWidth`, `alignH`, and `header = false` to omit the header cell.
---`width` sizes the header cell; `listWidth` overrides the row cell width,
---while `auto = true` makes the row cell grow into the remaining space.
---
---Opts: `name`, `size` (required Vector2), `rowHeight`, `scrollWidth`,
---`headerHeight`, `buttonHeight`, `columns`, `sortColumn`, `sortAscending`,
---`filter = { placeholder, width }`, `padding`, `actions`, `rows`, `onUpdate()`,
---`onItemClicked(row, index)`, `onItemRClicked(row, index)`,
---`onItemClickedAny(row, index, button)`, `onListClicked(button, row, index)`,
---`filterValue(row)`, and `tieBreak(row)`. Filtering defaults to lowercase
---`row.filterText` (or `row.name`); equal sort values tie-break on the same
---text and then `row.id`.
---
---Returns `content`, `size`, `setRows(rows)`, `setSort(id, ascending?)`,
---`setFilter(value)`, `getFilter()`, and `isTextInputFocused()`.
---The caller owns `content` and must destroy it through the UI root; the
---returned state is invalid after that root is destroyed.
---@param opts table
---@return table view
function ItemList.create(opts)
    opts = opts or {}
    assert(opts.size, "itemList.create requires size")

    local ColumnItem = getColumnItem()
    local theme = I.UIToolkit.getTheme()
    local baseName = opts.name or "item_list"
    local size = opts.size
    local rowHeight = opts.rowHeight or 32
    local scrollWidth = opts.scrollWidth or 14
    local columns = opts.columns or {}
    local padding = opts.padding or {}
    local horizontalPadding = padding.horizontal or v2(8, 0)
    local verticalPadding = padding.vertical or v2(0, 8)
    local headerListGap = padding.headerList or v2(0, 1)
    local rowGap = padding.row or v2(0, 8)
    local filterGap = padding.filter or v2(4, 0)

    local headerHeight = opts.headerHeight
        or (I.MWUI.templates.textNormal.props.textSize or theme.Sizes.textNormal) + 2 * theme.Sizes.padding
    local buttonHeight = opts.buttonHeight
        or (I.MWUI.templates.textNormal.props.textSize or theme.Sizes.textNormal)
            + 2 * (theme.Sizes.padding + theme.Sizes.border)
    local listContentWidth = size.x - scrollWidth - theme.Sizes.standardGap
        - 2 * (theme.Sizes.padding + theme.Sizes.border)

    local filterOpts = opts.filter or {}
    local filterWidth = filterOpts.width or (size.x - 72)
    local onUpdate = opts.onUpdate or function() end

    local columnById = {}
    for i = 1, #columns do
        local column = columns[i]
        columnById[column.id] = column
    end

    local rows = {}
    local sortColumn = opts.sortColumn
    if not sortColumn or not columnById[sortColumn] then
        for i = 1, #columns do
            if columns[i].sortKey then
                sortColumn = columns[i].id
                break
            end
        end
    end
    local sortAscending = opts.sortAscending ~= false
    local filterValue = ""
    local textInputFocused = false
    local headerTexts = {}
    local headerIcons = {}
    local headerHovered = {}
    local headerPressed = {}

    local function filterTextOf(row)
        local text = row.filterText
        if text == nil then text = row.name end
        if text == nil then return "" end
        return tostring(text):lower()
    end

    local function sortValueOf(row, column)
        local key = column.sortKey
        if not key then return "" end
        local value
        if type(key) == "function" then
            value = key(row)
        else
            value = row[key]
        end
        if type(value) == "function" then value = value() end
        if value == nil then return "" end
        return value
    end

    local function tieBreakOf(row)
        if opts.tieBreak then return opts.tieBreak(row) end
        return filterTextOf(row)
    end

    local function labelOf(column)
        local label = column.label
        if type(label) == "function" then label = label() end
        return tostring(label or column.id)
    end

    local function sortRows()
        local column = columnById[sortColumn]
        if not column then return end

        table.sort(rows, function(a, b)
            local left, right = sortValueOf(a, column), sortValueOf(b, column)
            if left == right then
                local nameA, nameB = tieBreakOf(a), tieBreakOf(b)
                if nameA ~= nameB then return nameA < nameB end
                return tostring(a.id or "") < tostring(b.id or "")
            end
            if sortAscending then return left < right end
            return left > right
        end)
    end

    local providerConfigs = {}
    for i = 1, #columns do
        local column = columns[i]
        local listWidth = column.listWidth
        if listWidth == nil then listWidth = column.width or 0 end
        local auto = column.auto
        if auto == true then
            listWidth = 0
            auto = 1
        end
        providerConfigs[i] = {
            id = column.id,
            render = column.render or ColumnItem.renderText,
            update = column.update,
            width = listWidth,
            auto = auto,
            arg = column.arg,
        }
    end
    local provider = ColumnItem:new()
    provider:init(providerConfigs, rowHeight)

    local listComponent = I.UIToolkit.Components.itemList {
        provider = provider,
        size = size,
        onItemClicked = opts.onItemClicked,
        onItemRClicked = opts.onItemRClicked,
        onItemClickedAny = opts.onItemClickedAny,
        onListClicked = opts.onListClicked,
        scrollWidth = opts.scrollWidth,
        slimScroll = opts.slimScroll,
        scrollStep = opts.scrollStep,
        noBorder = opts.noBorder,
    }

    local function applyFilter(value)
        filterValue = value or ""

        local query = tostring(filterValue):lower():match("^%s*(.-)%s*$")
        if query == "" then
            listComponent:setItems(rows)
            return
        end

        local visible = {}
        for i = 1, #rows do
            local row = rows[i]
            local text = opts.filterValue and opts.filterValue(row) or filterTextOf(row)
            if text and tostring(text):lower():find(query, 1, true) then
                visible[#visible + 1] = row
            end
        end
        listComponent:setItems(visible)
    end

    local filterEdit = I.UIToolkit.Components.textEdit {
        placeholder = tostring(filterOpts.placeholder or ""),
        width = filterWidth,
        onValueChanged = applyFilter,
    }
    widgets.trackTextEditFocus(filterEdit, function()
        textInputFocused = true
    end, function()
        textInputFocused = false
    end)

    local function headerColor(columnId)
        local selected = columnId == sortColumn
        if headerPressed[columnId] then
            return selected and SELECTED_PRESSED_TEXT_COLOR or PRESSED_TEXT_COLOR
        end
        if headerHovered[columnId] then
            return selected and SELECTED_HOVER_TEXT_COLOR or HOVER_TEXT_COLOR
        end
        return selected and SELECTED_TEXT_COLOR or NORMAL_TEXT_COLOR
    end

    local function sortIconResource(columnId)
        if columnId ~= sortColumn then return SORT_DEFAULT_TEXTURE end
        return sortAscending and SORT_ASC_TEXTURE or SORT_DESC_TEXTURE
    end

    local function paintHeader(columnId)
        local text = headerTexts[columnId]
        if not text then return end
        text.props.textColor = headerColor(columnId)
        onUpdate()
    end

    local function refreshHeaders()
        local changed = false
        for i = 1, #columns do
            local column = columns[i]
            if column.header ~= false then
                local columnId = column.id
                local text = headerTexts[columnId]
                local icon = headerIcons[columnId]
                local label = labelOf(column)
                local color = headerColor(columnId)
                local resource = sortIconResource(columnId)
                local visible = columnId == sortColumn and column.sortKey ~= nil

                if text then
                    if text.props.text ~= label then
                        text.props.text = label
                        changed = true
                    end
                    if text.props.textColor ~= color then
                        text.props.textColor = color
                        changed = true
                    end
                end
                if icon then
                    if icon.props.resource ~= resource then
                        icon.props.resource = resource
                        changed = true
                    end
                    if icon.props.visible ~= visible then
                        icon.props.visible = visible
                        changed = true
                    end
                    local iconWidth = visible and SORT_ICON_SIZE or 0
                    local currentSize = icon.props.size
                    if not currentSize or currentSize.x ~= iconWidth or currentSize.y ~= iconWidth then
                        icon.props.size = v2(iconWidth, iconWidth)
                        changed = true
                    end
                end
            end
        end
        if changed then onUpdate() end
    end

    local function setRows(newRows)
        rows = newRows or {}
        sortRows()
        applyFilter(filterValue)
    end

    local function setSort(columnId, ascending)
        local column = columnById[columnId]
        if not column or not column.sortKey then return end

        if ascending == nil then
            if sortColumn == columnId then
                sortAscending = not sortAscending
            else
                sortColumn = columnId
                sortAscending = true
            end
        else
            sortColumn = columnId
            sortAscending = ascending == true
        end

        sortRows()
        refreshHeaders()
        applyFilter(filterValue)
    end

    local function makeHeaderCell(column, x)
        local columnId = column.id
        local name = baseName .. "_header_" .. columnId
        local align = column.alignH or ui.ALIGNMENT.Start
        local visible = columnId == sortColumn and column.sortKey ~= nil

        local text = {
            name = name .. "_text",
            template = I.MWUI.templates.textNormal,
            props = {
                text = labelOf(column),
                textColor = headerColor(columnId),
                autoSize = true,
                textAlignV = ui.ALIGNMENT.Center,
                textAlignH = align,
                ignorePointerEvents = true,
            },
        }

        local gap = widgets.interval(v2(SORT_ICON_GAP, 0))
        gap.props.ignorePointerEvents = true

        local icon = {
            name = name .. "_sort_icon",
            type = ui.TYPE.Image,
            props = {
                resource = sortIconResource(columnId),
                color = SORT_ICON_COLOR,
                size = visible and v2(SORT_ICON_SIZE, SORT_ICON_SIZE) or v2(0, 0),
                visible = visible,
                ignorePointerEvents = true,
            },
        }

        headerTexts[columnId] = text
        headerIcons[columnId] = icon

        local items = align == ui.ALIGNMENT.End and { icon, gap, text } or { text, gap, icon }
        local events = {}
        if column.sortKey then
            events = {
                focusGain = async:callback(function()
                    headerHovered[columnId] = true
                    paintHeader(columnId)
                end),
                focusLoss = async:callback(function()
                    headerHovered[columnId] = nil
                    headerPressed[columnId] = nil
                    paintHeader(columnId)
                end),
                mousePress = async:callback(function(data)
                    if not data or data.button ~= 1 then return end
                    headerPressed[columnId] = true
                    paintHeader(columnId)
                end),
                mouseRelease = async:callback(function(data)
                    if not data or data.button ~= 1 then return end
                    headerPressed[columnId] = nil
                    paintHeader(columnId)
                end),
                mouseClick = async:callback(function()
                    setSort(columnId)
                end),
            }
        end

        return {
            name = name,
            type = ui.TYPE.Widget,
            props = {
                position = v2(x, 0),
                size = v2(column.width or 0, headerHeight),
            },
            userData = {
                textLayout = text,
                iconLayout = icon,
            },
            content = ui.content {
                {
                    name = name .. "_group",
                    type = ui.TYPE.Flex,
                    props = {
                        horizontal = true,
                        autoSize = true,
                        align = align,
                        arrange = ui.ALIGNMENT.Center,
                        ignorePointerEvents = true,
                    },
                    content = ui.content(items),
                },
            },
            events = events,
        }
    end

    local function buildHeaderRow()
        local cells = {}
        local x = 0
        for i = 1, #columns do
            local column = columns[i]
            if column.header ~= false then
                cells[#cells + 1] = makeHeaderCell(column, x)
            end
            x = x + (column.width or 0)
        end

        return {
            name = baseName .. "_header_row",
            type = ui.TYPE.Widget,
            props = {
                size = v2(listContentWidth, headerHeight),
                position = v2(
                    horizontalPadding.x + theme.Sizes.padding + theme.Sizes.border,
                    verticalPadding.y
                ),
            },
            content = ui.content(cells),
        }
    end

    local actionContent = ui.content {
        filterEdit.element,
        widgets.interval(filterGap),
    }
    local extraActions = asContent(opts.actions)
    for i = 1, #extraActions do
        actionContent[#actionContent + 1] = extraActions[i]
    end

    local contentSize = v2(
        size.x + horizontalPadding.x * 2,
        size.y + headerHeight + buttonHeight + headerListGap.y + rowGap.y + verticalPadding.y * 2
    )
    local listY = verticalPadding.y + headerHeight + headerListGap.y

    local content = ui.content {
        {
            name = baseName .. "_content",
            type = ui.TYPE.Widget,
            props = { size = contentSize },
            content = ui.content {
                buildHeaderRow(),
                {
                    name = baseName .. "_list_holder",
                    type = ui.TYPE.Widget,
                    props = {
                        size = size,
                        position = v2(horizontalPadding.x, listY),
                    },
                    content = ui.content { listComponent.element },
                },
                {
                    name = baseName .. "_action_row",
                    type = ui.TYPE.Flex,
                    props = {
                        horizontal = true,
                        autoSize = false,
                        size = v2(size.x, buttonHeight),
                        position = v2(horizontalPadding.x, listY + size.y + rowGap.y),
                        align = ui.ALIGNMENT.End,
                        arrange = ui.ALIGNMENT.Center,
                    },
                    content = actionContent,
                },
            },
        },
    }

    refreshHeaders()
    setRows(opts.rows or {})

    return {
        content = content,
        size = contentSize,
        setRows = setRows,
        setSort = setSort,
        setFilter = function(value)
            filterValue = value or ""
            if filterEdit.setValue then filterEdit:setValue(filterValue) end
            applyFilter(filterValue)
        end,
        getFilter = function() return filterValue end,
        isTextInputFocused = function() return textInputFocused end,
    }
end

return ItemList
